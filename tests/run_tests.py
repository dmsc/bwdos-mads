#!/usr/bin/env python3
"""Run the BW-DOS test suite under atarisim."""

from __future__ import annotations

import argparse
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import atrfs

ROOT = Path(__file__).resolve().parent.parent
TESTS = ROOT / "tests"

GEOMETRIES: dict[str, tuple[int, int]] = {
    "sd": (720, 128),
    "ed": (1040, 128),
    "dd": (720, 256),
    "dsdd": (1440, 256),
    "b1023": (1023, 128),
    "b1024": (1024, 128),
    "b2047": (2047, 256),
    "b2048": (2048, 256),
    "b4095": (4095, 256),
    "b4096": (4096, 256),
    "hd8": (65535, 128),
    "hd16": (65535, 256),
}

STANDARD_GEOMS = ["sd", "ed", "dd", "dsdd"]
LARGE_GEOMS = ["hd8", "hd16"]
BOUNDARY_GEOMS = ["b1023", "b1024", "b2047", "b2048", "b4095", "b4096"]


@dataclass
class TestDef:
    name: str
    asm: str
    geoms: list[str]
    checkpoint_geoms: list[str] = field(default_factory=list)
    fixtures: callable | None = None
    expected: callable | None = None
    multi_geoms: list[str] | None = None
    multi_fixtures: callable | None = None
    multi_expected: callable | None = None
    slot_geoms: list[tuple[int, str | None]] | None = None
    slot_fixtures: callable | None = None
    slot_raw_fixtures: callable | None = None
    raw_units: set[int] = field(default_factory=set)
    slot_expected: callable | None = None
    startup: bytes | None = None
    stdin_data: bytes | None = None
    cart_asm: str | None = None


def run(cmd: list[str], *, timeout: float | None = 60,
        input_data: bytes | None = None) -> subprocess.CompletedProcess:
    kw = {}
    if input_data is not None:
        kw["input"] = input_data
    else:
        kw["stdin"] = subprocess.DEVNULL
    return subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          timeout=timeout, check=False, **kw)


def ensure_dirs(path: Path) -> None:
    path.mkdir(parents=True, exist_ok=True)


def get_templates(mkatr: str, build_dir: Path) -> dict[int, bytes]:
    tdir = build_dir / "templates"
    ensure_dirs(tdir)
    dummy = tdir / "dummy.bin"
    if not dummy.exists():
        dummy.write_bytes(b"x")
    templates: dict[int, bytes] = {}
    for ssz, size in ((128, 92160), (256, 184320)):
        atr_path = tdir / f"template{ssz}.atr"
        if not atr_path.exists():
            p = run([mkatr, "-s", str(size), str(atr_path), str(dummy)])
            if p.returncode != 0 or not atr_path.exists():
                raise SystemExit(
                    f"failed to build template image with mkatr: {p.stderr.decode(errors='replace')}"
                )
        img = atrfs.AtrImage.load(atr_path)
        if img.sec_size != ssz or img.sec_count < 3:
            raise SystemExit(f"bad template geometry {atr_path}")
        templates[ssz] = b"".join(bytes(img.sectors[i][:128]) for i in range(3))
    return templates


def compile_test(mads: str, asm_path: Path, out_path: Path, defines: dict[str, int | str],
                 include_tests: Path) -> None:
    ensure_dirs(out_path.parent)
    cmd = [mads, f"-i:{include_tests}", f"-o:{out_path}"]
    for k, v in defines.items():
        cmd += [f"-d:{k}={v}"]
    cmd.append(str(asm_path))
    p = run(cmd)
    if p.returncode != 0:
        raise RuntimeError(
            f"MADS failed for {asm_path}:\n{p.stdout.decode(errors='replace')}\n"
            f"{p.stderr.decode(errors='replace')}"
        )


def build_cart(mads: str, asm_path: Path, out_path: Path) -> None:
    ensure_dirs(out_path.parent)
    obx_path = out_path.with_suffix(".obx")
    p = run([mads, f"-o:{obx_path}", str(asm_path)])
    if p.returncode != 0:
        raise RuntimeError(
            f"MADS failed for {asm_path}:\n{p.stdout.decode(errors='replace')}\n"
            f"{p.stderr.decode(errors='replace')}"
        )
    data = obx_path.read_bytes()
    if len(data) != 0x2000:
        raise RuntimeError(f"cartridge image {asm_path} is {len(data)} bytes, expected 8192")
    checksum = sum(data) & 0xFFFFFFFF
    out_path.write_bytes(struct.pack(">4sIII", b"CART", 1, checksum, 0) + data)


def source_checkpoint_steps(asm_path: Path) -> list[int]:
    text = asm_path.read_text(errors="replace")
    steps = []
    cur = 0
    for line in text.splitlines():
        line = line.split(";", 1)[0]
        m = re.search(r"\bSETSTEP\s+([0-9]+)", line, re.I)
        if m:
            cur = int(m.group(1))
        if re.search(r"\bCHECKPOINT\b", line, re.I):
            steps.append(cur)
    return steps


class Suite:
    def __init__(self, args):
        self.args = args
        self.mads = args.mads
        self.mkatr = args.mkatr
        self.atarisim = args.atarisim
        self.build = Path(args.build_dir)
        ensure_dirs(self.build)
        self.templates = get_templates(self.mkatr, self.build)
        self.dos_data = (ROOT / "build/disk/dos/xbw14d.dos").read_bytes()
        raw_lab = ROOT / "build/lst/xbw14d.lab"
        self.dos_lab = self.build / "xbw14d.lab"
        if raw_lab.exists():
            lines = []
            for line in raw_lab.read_text(errors="replace").splitlines():
                if re.match(r"^[0-9a-fA-F]{2}\s+[0-9a-fA-F]{4}\s+\S", line):
                    lines.append(line)
            self.dos_lab.write_text("\n".join(lines) + "\n")
        self.test_labels = []
        self.profile_enabled = bool(args.profile)
        self.profile_bin = self.build / "atarisim-profile.bin"
        self.profile_txt = self.build / "atarisim-profile.prof"
        if self.profile_enabled:
            for p in (self.profile_bin, self.profile_txt):
                if p.exists():
                    p.unlink()
        self.total_runs = 0

    def base_files(self, test_com: bytes, startup: bytes = b"TEST\x9b"):
        return {
            "DOS/XBW14D.DOS": self.dos_data,
            "STARTUP.BAT": startup,
            "TEST.COM": test_com,
        }

    def make_base_image(self, test: TestDef, geom_name: str, test_com: bytes) -> atrfs.AtrImage:
        nsec, ssz = GEOMETRIES[geom_name]
        b = atrfs.SpartafsBuilder(ssz, nsec, self.templates,
                                  volume=f"TEST{geom_name[:4]}".encode("ascii"))
        dos = b.root.add_dir("DOS")
        boot = dos.add_file("XBW14D.DOS", self.dos_data)
        b.boot_node = boot
        b.root.add_file("STARTUP.BAT",
                        test.startup if test.startup is not None else b"TEST\x9b")
        b.root.add_file("TEST.COM", test_com)
        if test.fixtures is not None:
            test.fixtures(b, geom_name)
        return b.build()

    def run_atarisim_paths(self, atr_paths: list[Path], profile: bool,
                           input_data: bytes | None = None,
                           cart_path: Path | None = None) -> subprocess.CompletedProcess:
        cmd = [
            self.atarisim,
            "-o", "noeditor",
            "-W",
        ]
        if cart_path is not None:
            cmd += ["-C", str(cart_path)]
        for p in atr_paths:
            cmd += ["-I", str(p)]
        if self.dos_lab.exists():
            cmd[1:1] = ["-l", str(self.dos_lab)]
        if profile:
            cmd += ["-P", str(self.profile_bin), "-p", str(self.profile_txt)]
        return run(cmd, timeout=self.args.timeout, input_data=input_data)

    def run_atarisim(self, atr_path: Path, work_dir: Path, profile: bool,
                     input_data: bytes | None = None,
                     cart_path: Path | None = None) -> subprocess.CompletedProcess:
        return self.run_atarisim_paths([atr_path], profile, input_data, cart_path)

    def run_atarisim_slots(self, slot_paths: list[tuple[int, Path | None]],
                           profile: bool,
                           input_data: bytes | None = None) -> subprocess.CompletedProcess:
        cmd = [self.atarisim, "-o", "noeditor", "-W"]
        for unit, path in slot_paths:
            val = str(path) if path is not None else ""
            cmd += ["-I", f"D{unit}={val}"]
        if self.dos_lab.exists():
            cmd[1:1] = ["-l", str(self.dos_lab)]
        if profile:
            cmd += ["-P", str(self.profile_bin), "-p", str(self.profile_txt)]
        return run(cmd, timeout=self.args.timeout, input_data=input_data)

    def check_guest(self, p: subprocess.CompletedProcess) -> tuple[bool, str]:
        out = p.stdout.decode("latin1", errors="replace")
        err = p.stderr.decode("latin1", errors="replace")
        if "TEST:PASS" not in out:
            return False, f"missing PASS marker\nstdout:\n{out}\nstderr:\n{err}"
        if "TEST:FAIL" in out:
            return False, f"guest test failed\nstdout:\n{out}\nstderr:\n{err}"
        # The test intentionally ends with BRK; accept only that diagnostic.
        nonempty = [l for l in err.splitlines() if l.strip()]
        bad = [l for l in nonempty if "BRK instruction executed" not in l]
        if bad:
            return False, f"unexpected simulator diagnostics:\n{err}"
        return True, out

    def compare_expected(self, files: dict[str, bytes], dirs: set[str],
                         expected: tuple[dict[str, bytes], set[str]]):
        exp_files, exp_dirs = expected
        if set(files) != set(exp_files):
            missing = sorted(set(exp_files) - set(files))
            extra = sorted(set(files) - set(exp_files))
            raise AssertionError(f"file set mismatch: missing={missing} extra={extra}")
        for name, exp in exp_files.items():
            got = files[name]
            if got != exp:
                if len(got) != len(exp):
                    raise AssertionError(
                        f"{name}: length {len(got)} != expected {len(exp)}"
                    )
                for i, (a, b) in enumerate(zip(got, exp)):
                    if a != b:
                        raise AssertionError(
                            f"{name}: byte {i} = 0x{a:02x}, expected 0x{b:02x}"
                        )
        if dirs != exp_dirs:
            raise AssertionError(f"dirs {sorted(dirs)} != expected {sorted(exp_dirs)}")

    def run_one(self, test: TestDef, geom: str, test_com: bytes, stop_after: int,
                expected: tuple[dict[str, bytes], set[str]] | None,
                cart_path: Path | None = None) -> tuple[bool, str]:
        run_dir = self.build / "runs" / test.name / f"{geom}-stop{stop_after}"
        ensure_dirs(run_dir)
        base = self.make_base_image(test, geom, test_com)
        base_path = run_dir / "base.atr"
        run_path = run_dir / "work.atr"
        base_path.write_bytes(base.to_bytes())
        run_path.write_bytes(base.to_bytes())
        prof = self.profile_enabled and stop_after == 0
        try:
            p = self.run_atarisim(run_path, run_dir, prof, test.stdin_data, cart_path)
        except subprocess.TimeoutExpired:
            return False, "atarisim timeout"
        ok, msg = self.check_guest(p)
        if not ok:
            (run_dir / "stdout.txt").write_bytes(p.stdout)
            (run_dir / "stderr.txt").write_bytes(p.stderr)
            return False, msg
        try:
            files, dirs, _ = atrfs.verify_image(run_path)
            if expected is not None:
                self.compare_expected(files, dirs, expected)
        except Exception as e:
            (run_dir / "stdout.txt").write_bytes(p.stdout)
            (run_dir / "stderr.txt").write_bytes(p.stderr)
            return False, f"filesystem verification failed: {e}"
        # Remove successful run artifacts to keep build directory small
        if run_dir.exists():
            shutil.rmtree(run_dir)
        return True, ""


    def make_multi_bases(self, test: TestDef, test_com: bytes) -> list[atrfs.AtrImage]:
        images = []
        for unit, geom in enumerate(test.multi_geoms, start=1):
            nsec, ssz = GEOMETRIES[geom]
            b = atrfs.SpartafsBuilder(ssz, nsec, self.templates,
                                      volume=f"DSK{unit}".encode("ascii"))
            if unit == 1:
                dos = b.root.add_dir("DOS")
                boot = dos.add_file("XBW14D.DOS", self.dos_data)
                b.boot_node = boot
                b.root.add_file("STARTUP.BAT",
                                test.startup if test.startup is not None else b"TEST\x9b")
                b.root.add_file("TEST.COM", test_com)
            if test.multi_fixtures is not None:
                test.multi_fixtures(b, unit, geom)
            images.append(b.build())
        return images

    def run_multi_one(self, test: TestDef, test_com: bytes, stop_after: int,
                      expected_list: list[tuple[dict[str, bytes], set[str]]] | None
                      ) -> tuple[bool, str]:
        run_dir = self.build / "runs" / test.name / f"multi-stop{stop_after}"
        ensure_dirs(run_dir)
        bases = self.make_multi_bases(test, test_com)
        work_paths = []
        for i, img in enumerate(bases, start=1):
            data = img.to_bytes()
            (run_dir / f"d{i}.base.atr").write_bytes(data)
            wp = run_dir / f"d{i}.atr"
            wp.write_bytes(data)
            work_paths.append(wp)
        prof = self.profile_enabled and stop_after == 0
        try:
            p = self.run_atarisim_paths(work_paths, prof, test.stdin_data)
        except subprocess.TimeoutExpired:
            return False, "atarisim timeout"
        ok, msg = self.check_guest(p)
        if not ok:
            (run_dir / "stdout.txt").write_bytes(p.stdout)
            (run_dir / "stderr.txt").write_bytes(p.stderr)
            return False, msg
        try:
            for i, wp in enumerate(work_paths):
                files, dirs, _ = atrfs.verify_image(wp)
                if expected_list is not None:
                    self.compare_expected(files, dirs, expected_list[i])
        except Exception as e:
            (run_dir / "stdout.txt").write_bytes(p.stdout)
            (run_dir / "stderr.txt").write_bytes(p.stderr)
            return False, f"disk {i + 1}: filesystem verification failed: {e}"
        if run_dir.exists():
            shutil.rmtree(run_dir)
        return True, ""

    def run_multi_test(self, test: TestDef):
        asm_path = TESTS / test.asm
        steps = source_checkpoint_steps(asm_path)
        geom = test.multi_geoms[0]
        nsec, ssz = GEOMETRIES[geom]
        comp_dir = self.build / "compiled" / test.name / f"multi-{geom}"
        com_path = comp_dir / "TEST.COM"
        defines = {"SECTOR_SIZE": ssz, "DISK_SECTORS": nsec, "STOP_AFTER": 0}
        try:
            compile_test(self.mads, asm_path, com_path, defines, TESTS)
        except Exception as e:
            print(f"FAIL {test.name}: {e}", file=sys.stderr)
            self.fail = True
            return
        test_com = com_path.read_bytes()
        expected = (test.multi_expected(test_com, self.dos_data, test.multi_geoms)
                    if test.multi_expected else None)
        ok, msg = self.run_multi_one(test, test_com, 0, expected)
        if ok:
            print(f"PASS {test.name}/multi")
        else:
            print(f"FAIL {test.name}/multi: {msg}", file=sys.stderr)
            self.fail = True
        if test.checkpoint_geoms and steps:
            for stop in steps:
                if stop == 0:
                    continue
                cdir = self.build / "compiled" / test.name / "multi" / f"stop{stop}"
                cpath = cdir / "TEST.COM"
                defs = dict(defines)
                defs["STOP_AFTER"] = stop
                try:
                    compile_test(self.mads, asm_path, cpath, defs, TESTS)
                except Exception as e:
                    print(f"FAIL {test.name}/multi/stop{stop}: {e}", file=sys.stderr)
                    self.fail = True
                    continue
                ok2, msg2 = self.run_multi_one(test, cpath.read_bytes(), stop, None)
                if ok2:
                    print(f"PASS {test.name}/multi/stop{stop}")
                else:
                    print(f"FAIL {test.name}/multi/stop{stop}: {msg2}", file=sys.stderr)
                    self.fail = True


    def make_slot_bases(self, test: TestDef, test_com: bytes):
        bases = []
        for unit, geom in test.slot_geoms:
            if geom is None:
                bases.append((unit, None))
                continue
            raw = None
            if test.slot_raw_fixtures is not None:
                raw = test.slot_raw_fixtures(unit, geom)
            if raw is not None:
                bases.append((unit, raw))
                continue
            nsec, ssz = GEOMETRIES[geom]
            b = atrfs.SpartafsBuilder(ssz, nsec, self.templates,
                                      volume=f"DSK{unit}".encode("ascii"))
            if unit == 1:
                dos = b.root.add_dir("DOS")
                boot = dos.add_file("XBW14D.DOS", self.dos_data)
                b.boot_node = boot
                b.root.add_file("STARTUP.BAT",
                                test.startup if test.startup is not None else b"TEST\x9b")
                b.root.add_file("TEST.COM", test_com)
            if test.slot_fixtures is not None:
                test.slot_fixtures(b, unit, geom)
            bases.append((unit, b.build().to_bytes()))
        return bases

    def run_slot_one(self, test: TestDef, test_com: bytes, stop_after: int,
                     expected_dict: dict[int, tuple[dict[str, bytes], set[str]]] | None
                     ) -> tuple[bool, str]:
        run_dir = self.build / "runs" / test.name / f"slots-stop{stop_after}"
        ensure_dirs(run_dir)
        bases = self.make_slot_bases(test, test_com)
        slot_paths: list[tuple[int, Path | None]] = []
        present_units: list[int] = []
        for unit, data in bases:
            if data is None:
                slot_paths.append((unit, None))
                continue
            (run_dir / f"d{unit}.base.atr").write_bytes(data)
            wp = run_dir / f"d{unit}.atr"
            wp.write_bytes(data)
            slot_paths.append((unit, wp))
            present_units.append(unit)
        prof = self.profile_enabled and stop_after == 0
        try:
            p = self.run_atarisim_slots(slot_paths, prof, test.stdin_data)
        except subprocess.TimeoutExpired:
            return False, "atarisim timeout"
        ok, msg = self.check_guest(p)
        if not ok:
            (run_dir / "stdout.txt").write_bytes(p.stdout)
            (run_dir / "stderr.txt").write_bytes(p.stderr)
            return False, msg
        try:
            for unit, wp in slot_paths:
                if wp is None:
                    continue
                if unit in test.raw_units:
                    base = (run_dir / f"d{unit}.base.atr").read_bytes()
                    if wp.read_bytes() != base:
                        raise AssertionError(f"disk D{unit}: raw image changed")
                    continue
                files, dirs, _ = atrfs.verify_image(wp)
                if expected_dict is not None:
                    self.compare_expected(files, dirs, expected_dict[unit])
        except Exception as e:
            (run_dir / "stdout.txt").write_bytes(p.stdout)
            (run_dir / "stderr.txt").write_bytes(p.stderr)
            return False, f"disk D{unit}: filesystem verification failed: {e}"
        if run_dir.exists():
            shutil.rmtree(run_dir)
        return True, ""

    def run_slot_test(self, test: TestDef):
        asm_path = TESTS / test.asm
        steps = source_checkpoint_steps(asm_path)
        geom = next(g for u, g in test.slot_geoms if u == 1)
        nsec, ssz = GEOMETRIES[geom]
        comp_dir = self.build / "compiled" / test.name / f"slots-{geom}"
        com_path = comp_dir / "TEST.COM"
        defines = {"SECTOR_SIZE": ssz, "DISK_SECTORS": nsec, "STOP_AFTER": 0}
        try:
            compile_test(self.mads, asm_path, com_path, defines, TESTS)
        except Exception as e:
            print(f"FAIL {test.name}: {e}", file=sys.stderr)
            self.fail = True
            return
        test_com = com_path.read_bytes()
        expected = (test.slot_expected(test_com, self.dos_data, test.slot_geoms)
                    if test.slot_expected else None)
        ok, msg = self.run_slot_one(test, test_com, 0, expected)
        if ok:
            print(f"PASS {test.name}/slots")
        else:
            print(f"FAIL {test.name}/slots: {msg}", file=sys.stderr)
            self.fail = True
        if test.checkpoint_geoms and steps:
            for stop in steps:
                if stop == 0:
                    continue
                cdir = self.build / "compiled" / test.name / "slots" / f"stop{stop}"
                cpath = cdir / "TEST.COM"
                defs = dict(defines)
                defs["STOP_AFTER"] = stop
                try:
                    compile_test(self.mads, asm_path, cpath, defs, TESTS)
                except Exception as e:
                    print(f"FAIL {test.name}/slots/stop{stop}: {e}", file=sys.stderr)
                    self.fail = True
                    continue
                ok2, msg2 = self.run_slot_one(test, cpath.read_bytes(), stop, None)
                if ok2:
                    print(f"PASS {test.name}/slots/stop{stop}")
                else:
                    print(f"FAIL {test.name}/slots/stop{stop}: {msg2}", file=sys.stderr)
                    self.fail = True

    def run_test(self, test: TestDef):
        if test.slot_geoms:
            return self.run_slot_test(test)
        if test.multi_geoms:
            return self.run_multi_test(test)
        asm_path = TESTS / test.asm
        steps = source_checkpoint_steps(asm_path)
        cart_path = None
        if test.cart_asm:
            cart_path = self.build / "compiled" / test.name / "TESTCAR.CAR"
            try:
                build_cart(self.mads, TESTS / test.cart_asm, cart_path)
            except Exception as e:
                print(f"FAIL {test.name}: {e}", file=sys.stderr)
                self.fail = True
                return
        for geom in test.geoms:
            nsec, ssz = GEOMETRIES[geom]
            comp_dir = self.build / "compiled" / test.name / geom
            com_path = comp_dir / "TEST.COM"
            defines = {
                "SECTOR_SIZE": ssz,
                "DISK_SECTORS": nsec,
                "STOP_AFTER": 0,
            }
            try:
                compile_test(self.mads, asm_path, com_path, defines, TESTS)
            except Exception as e:
                print(f"FAIL {test.name}/{geom}: {e}", file=sys.stderr)
                self.fail = True
                continue
            test_com = com_path.read_bytes()
            expected = test.expected(test_com, self.dos_data, geom) if test.expected else None
            ok, msg = self.run_one(test, geom, test_com, 0, expected, cart_path)
            if ok:
                print(f"PASS {test.name}/{geom}")
            else:
                print(f"FAIL {test.name}/{geom}: {msg}", file=sys.stderr)
                self.fail = True
            # Checkpoint prefix runs: stop after each mutation and verify
            # filesystem structural consistency.
            if geom in test.checkpoint_geoms and steps:
                # Build a variant that stops at each checkpoint step; we can
                # reuse same binary because STOP_AFTER is a runtime ZP var
                # initialized from build define; compile per stop value.
                for stop in steps:
                    if stop == 0:
                        continue
                    cdir = self.build / "compiled" / test.name / geom / f"stop{stop}"
                    cpath = cdir / "TEST.COM"
                    defs = dict(defines)
                    defs["STOP_AFTER"] = stop
                    try:
                        compile_test(self.mads, asm_path, cpath, defs, TESTS)
                    except Exception as e:
                        print(f"FAIL {test.name}/{geom}/stop{stop}: {e}", file=sys.stderr)
                        self.fail = True
                        continue
                    ok2, msg2 = self.run_one(test, geom, cpath.read_bytes(), stop, None, cart_path)
                    if ok2:
                        print(f"PASS {test.name}/{geom}/stop{stop}")
                    else:
                        print(f"FAIL {test.name}/{geom}/stop{stop}: {msg2}", file=sys.stderr)
                        self.fail = True


# ---------------------------------------------------------------------------
# Test definitions

def test_files_fixtures(b, geom):
    pass


def test_files_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "F1.DAT": b"ABCDEF",
        "F2.DAT": atrfs.pattern_bytes(30, 5) + bytes((0xAA, 0xBB, 0xCC, 0xDD)),
    }
    return files, {"DOS"}


TESTS_DEFS = [
    TestDef(
        name="files",
        asm="test_files.asm",
        geoms=STANDARD_GEOMS + LARGE_GEOMS + BOUNDARY_GEOMS,
        checkpoint_geoms=["sd", "dd"],
        fixtures=test_files_fixtures,
        expected=test_files_expected,
    ),
]


def test_sizes_expected(test_com, dos_data, geom):
    ssz = GEOMETRIES[geom][1]
    keeplen = (ssz // 2 - 2) * ssz
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "KEEP.DAT": atrfs.pattern_bytes(keeplen, 11),
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA = [
    TestDef(
        name="sizes",
        asm="test_sizes.asm",
        geoms=STANDARD_GEOMS + LARGE_GEOMS,
        checkpoint_geoms=["sd", "dd"],
        expected=test_sizes_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA


def test_dirs_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "DIR1/A.DAT": b"AAA",
        "DIR1/SUB/B.DAT": b"BBBBB",
        "DIR1/SUB/REL.DAT": b"RRRR",
        "ROOT.DAT": b"ROOT",
    }
    return files, {"DOS", "DIR1", "DIR1/SUB"}


TESTS_DEFS_EXTRA2 = [
    TestDef(
        name="dirs",
        asm="test_dirs.asm",
        geoms=STANDARD_GEOMS + LARGE_GEOMS,
        checkpoint_geoms=["sd", "dd"],
        expected=test_dirs_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA2


def test_channels_fixtures(b, geom):
    b.root.add_file("R1.DAT", atrfs.pattern_bytes(32, 1))
    b.root.add_file("R2.DAT", atrfs.pattern_bytes(48, 2))
    b.root.add_file("APP.DAT", atrfs.pattern_bytes(8, 3))
    b.root.add_file("SAME.DAT", atrfs.pattern_bytes(32, 8))
    dira = b.root.add_dir("DIRA")
    dira.add_file("DA.DAT", b"DA")
    for i in range(6):
        b.root.add_file(f"M{i}.DAT", f"FILE{i}".encode())


def test_channels_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "R1.DAT": atrfs.pattern_bytes(32, 1),
        "R2.DAT": atrfs.pattern_bytes(48, 2),
        "APP.DAT": atrfs.pattern_bytes(8, 3) + b"TAIL",
        "OUT1.DAT": atrfs.pattern_bytes(32, 4),
        "OUT2.DAT": atrfs.pattern_bytes(8, 7),
        "SAME.DAT": atrfs.pattern_bytes(32, 8),
        "DIRA/DA.DAT": b"DA",
        **{f"M{i}.DAT": f"FILE{i}".encode() for i in range(6)},
    }
    return files, {"DOS", "DIRA"}


TESTS_DEFS_EXTRA3 = [
    TestDef(
        name="channels",
        asm="test_channels.asm",
        geoms=STANDARD_GEOMS + LARGE_GEOMS,
        checkpoint_geoms=["sd", "dd"],
        fixtures=test_channels_fixtures,
        expected=test_channels_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA3


def multidisk_fixtures(b, unit, geom):
    if unit == 2:
        b.root.add_file("PRE.DAT", atrfs.pattern_bytes(16, 21))
        ddir = b.root.add_dir("DDIR")
        ddir.add_file("DFILE.DAT", b"D2DATA")
    elif unit == 3:
        b.root.add_file("PRE.DAT", atrfs.pattern_bytes(16, 31))
    elif unit == 4:
        b.root.add_file("PRE.DAT", atrfs.pattern_bytes(16, 41))
        d4dir = b.root.add_dir("D4DIR")
        d4dir.add_file("SUB.DAT", b"D4DATA")


def multidisk_expected(test_com, dos_data, geoms):
    d1 = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "OUT.DAT": atrfs.pattern_bytes(384, 51),
    }, {"DOS"}
    d2 = {
        "PRE.DAT": atrfs.pattern_bytes(16, 21),
        "DDIR/DFILE.DAT": b"D2DATA",
        "OUT.DAT": atrfs.pattern_bytes(384, 52),
    }, {"DDIR"}
    d3 = {
        "OUT.DAT": atrfs.pattern_bytes(384, 53),
    }, set()
    d4 = {
        "PRE.DAT": atrfs.pattern_bytes(16, 41),
        "D4DIR/SUB.DAT": b"D4DATA",
        "OUT.DAT": atrfs.pattern_bytes(384, 54),
    }, {"D4DIR"}
    return [d1, d2, d3, d4]


TESTS_DEFS_EXTRA4 = [
    TestDef(
        name="multidisk",
        asm="test_multidisk.asm",
        geoms=[],
        checkpoint_geoms=["multi"],
        multi_geoms=["sd", "dd", "ed", "dsdd"],
        multi_fixtures=multidisk_fixtures,
        multi_expected=multidisk_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA4


def configure_filler_leave(b, fill_node, ssz, leave=2):
    cap = b.cap
    def count_with(chunks):
        total = 0
        def rec(n):
            nonlocal total
            if n.is_dir:
                for ch in n.entries:
                    rec(ch)
                L = 23 * (1 + len(n.entries))
            else:
                L = chunks * ssz if n is fill_node else len(n.content)
            nd = (L + ssz - 1) // ssz if L else 0
            nm = max(1, (nd + cap - 1) // cap)
            total += nd + nm
        rec(b.root)
        return total
    avail = b.nsec - b.csec + 1
    while True:
        target = avail - leave
        found = None
        for d in range(0, target + 1):
            if count_with(d) == target:
                found = d
                break
        if found is not None:
            break
        leave += 1
    fill_node.content = b"\x00" * (found * ssz)


def limits_fixtures(b, geom):
    ssz = GEOMETRIES[geom][1]
    b.root.add_file("GROW.DAT", atrfs.pattern_bytes(ssz, 60))
    fill = b.root.add_file("FILL.DAT", b"")
    configure_filler_leave(b, fill, ssz, leave=2)


def limits_expected(test_com, dos_data, geom):
    ssz = GEOMETRIES[geom][1]
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "AFTER.DAT": atrfs.pattern_bytes(2 * ssz, 70),
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA5 = [
    TestDef(
        name="limits",
        asm="test_limits.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=["sd", "dd"],
        fixtures=limits_fixtures,
        expected=limits_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA5


def highsectors_fixtures(b, geom):
    ssz = GEOMETRIES[geom][1]
    b.root.add_file("HIGH.DAT", atrfs.pattern_bytes(3 * ssz, 81), high=True)
    b.root.add_file("HIGHDEL.DAT", atrfs.pattern_bytes(ssz, 82), high=True)


def highsectors_expected(test_com, dos_data, geom):
    ssz = GEOMETRIES[geom][1]
    high = bytearray(atrfs.pattern_bytes(3 * ssz, 81))
    high[8:12] = b"WXYZ"
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "HIGH.DAT": bytes(high),
        "AFTER.DAT": atrfs.pattern_bytes(ssz, 83),
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA6 = [
    TestDef(
        name="highsectors",
        asm="test_highsectors.asm",
        geoms=BOUNDARY_GEOMS + LARGE_GEOMS,
        checkpoint_geoms=[],
        fixtures=highsectors_fixtures,
        expected=highsectors_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA6


def meta_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "FINAL.DAT": b"META",
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA7 = [
    TestDef(
        name="meta",
        asm="test_meta.asm",
        geoms=STANDARD_GEOMS + LARGE_GEOMS,
        checkpoint_geoms=["sd", "dd"],
        expected=meta_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA7


def dirfull_fixtures(b, geom):
    fdir = b.root.add_dir("FULLDIR")
    for i in range(1430):
        fdir.add_file(f"F{i:04d}", b"")


def dirfull_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "FULLDIR/NEW.DAT": b"NEWD",
    }
    for i in range(1, 1430):
        files[f"FULLDIR/F{i:04d}"] = b""
    return files, {"DOS", "FULLDIR"}


TESTS_DEFS_EXTRA8 = [
    TestDef(
        name="dirfull",
        asm="test_dirfull.asm",
        geoms=["hd8", "hd16"],
        checkpoint_geoms=[],
        fixtures=dirfull_fixtures,
        expected=dirfull_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA8




def swap_fixtures(b, unit, geom):
    if unit == 1:
        b.volume = b"SAMVOL  "
        b.seq = 1
        b.random_id = 0x11
        b.root.add_file("ORIG.DAT", b"ORIGINAL")
    elif unit == 8:
        b.volume = b"ALT8    "
        b.seq = 8
        b.random_id = 0x22
        b.root.add_file("NEW8.DAT", b"ALT8")
    elif unit == 4:
        b.volume = b"SAMVOL  "
        b.seq = 2
        b.random_id = 0x33
        b.root.add_file("SAMEVOL.DAT", b"FROM11")
    elif unit == 10:
        b.volume = b"GEOM256 "
        b.seq = 12
        b.random_id = 0x44
        b.root.add_file("GEO.DAT", atrfs.pattern_bytes(300, 91))


def swap_expected(test_com, dos_data, slot_geoms):
    return {
        1: ({
            "DOS/XBW14D.DOS": dos_data,
            "STARTUP.BAT": b"TEST\x9b",
            "TEST.COM": test_com,
            "ORIG.DAT": b"ORIGINAL",
        }, {"DOS"}),
        8: ({"NEW8.DAT": b"ALT8", "W8.DAT": b"WRITTEN10"}, set()),
        4: ({"SAMEVOL.DAT": b"FROM11", "W4.DAT": b"WRITTEN11"}, set()),
        10: ({"GEO.DAT": atrfs.pattern_bytes(300, 91),
              "GWRITE.DAT": atrfs.pattern_bytes(300, 92)}, set()),
    }


TESTS_DEFS_EXTRA9 = [
    TestDef(
        name="swap",
        asm="test_swap.asm",
        geoms=[],
        checkpoint_geoms=["slots"],
        slot_geoms=[(1, "sd"), (4, "sd"), (8, "sd"), (10, "dd"), (13, None)],
        slot_fixtures=swap_fixtures,
        slot_expected=swap_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA9


CLI_README = b"README CONTENT\x9b"
CLI_STARTUP_LINES = [
    b"; comment line",
    b"  MD D1:CLIDIR",
    b"MD D1:CLIDIR>SUB",
    b"CD D1:CLIDIR",
    b"CD D1:>",
    b"TYPE D1:README.TXT",
    b"MAN D1:README.TXT",
    b"DIR D1:CLIDIR",
    b"DIRS D1:",
    b"PAUSE Hello",
    b"D:TYPE README.TXT",
    b"-SUB",
]
CLI_STARTUP = b"".join(l + b"\x9b" for l in CLI_STARTUP_LINES)
CLI_SUB_LINES = [
    b"; nested batch",
    b"MD D1:CLIDIR>SUB>DEEP",
    b"TYPE D1:README.TXT",
]
CLI_SUB = b"".join(l + b"\x9b" for l in CLI_SUB_LINES)


def cli_fixtures(b, geom):
    b.root.add_file("README.TXT", CLI_README)
    b.root.add_file("SUB.BAT", CLI_SUB)
    b.root.add_file("PAUSE.COM",
                    (ROOT / "build/disk/dos/pause.com").read_bytes())


def cli_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": CLI_STARTUP,
        "TEST.COM": test_com,
        "README.TXT": CLI_README,
        "SUB.BAT": CLI_SUB,
        "PAUSE.COM": (ROOT / "build/disk/dos/pause.com").read_bytes(),
    }
    return files, {"DOS", "CLIDIR", "CLIDIR/SUB", "CLIDIR/SUB/DEEP"}


TESTS_DEFS_EXTRA10 = [
    TestDef(
        name="cli",
        asm="test_cli.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=[],
        fixtures=cli_fixtures,
        expected=cli_expected,
        startup=CLI_STARTUP,
        stdin_data=b"\nTEST\n",
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA10


CLI_ERR_STARTUP = b"; error path\x9b  BADCMD\x9b"


def clierr_fixtures(b, geom):
    b.root.add_file("README.TXT", CLI_README)


def clierr_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": CLI_ERR_STARTUP,
        "TEST.COM": test_com,
        "README.TXT": CLI_README,
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA11 = [
    TestDef(
        name="clierr",
        asm="test_cli.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=[],
        fixtures=clierr_fixtures,
        expected=clierr_expected,
        startup=CLI_ERR_STARTUP,
        stdin_data=b"TEST\n",
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA11


RUNPRG_BYTES = bytes.fromhex(
    # long segment $2000-$2004: LDA #$5A; STA $A0; RTS
    "ffff00200420a95a85a060"
    # short segment $2010-$2014: LDA #$77; STA $A1; RTS
    "10201420a97785a160"
    # short segment $02E2-$02E3: INIT vector -> $2010
    "e202e3021020"
    # short segment $02E0-$02E1: RUN vector -> $2000
    "e002e1020020"
)
PLAIN_BYTES = b"NOTBINARY"
POINT_BYTES = b"12345678"


def api_fixtures(b, geom):
    b.volume = b"APIVOL  "
    b.seq = 0x2A
    b.random_id = 0xA5
    b.root.add_file("RUNPRG.COM", RUNPRG_BYTES)
    b.root.add_file("PLAIN.DAT", PLAIN_BYTES)
    b.root.add_file("POINT.DAT", POINT_BYTES)


def api_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "RUNPRG.COM": RUNPRG_BYTES,
        "PLAIN.DAT": PLAIN_BYTES,
        "POINT.DAT": POINT_BYTES,
        "APIT1.DAT": b"T1",
        "APIT2.DAT": b"T2",
        "APIHCP.TXT": b"HCPY",
        "APPA.DAT": b"BASENEW",
    }
    return files, {"DOS", "APIDIR"}


TESTS_DEFS_EXTRA12 = [
    TestDef(
        name="api",
        asm="test_api.asm",
        geoms=STANDARD_GEOMS + LARGE_GEOMS,
        checkpoint_geoms=[],
        fixtures=api_fixtures,
        expected=api_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA12


PRINT_STARTUP = (
    b"PRINT D1:HCOPY.TXT\x9b"
    b"TYPE D1:README.TXT\x9b"
    b"PRINT\x9b"
    b"TEST\x9b"
)
PRINT_HCOPY = (
    b"\x9bD1:TYPE D1:README.TXT\x9b"
    b"README CONTENT\x9b"
    b"\x9bD1:PRINT\x9b"
)


def print_fixtures(b, geom):
    b.root.add_file("README.TXT", CLI_README)


def print_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": PRINT_STARTUP,
        "TEST.COM": test_com,
        "README.TXT": CLI_README,
        "HCOPY.TXT": PRINT_HCOPY,
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA13 = [
    TestDef(
        name="print",
        asm="test_cli.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=[],
        fixtures=print_fixtures,
        expected=print_expected,
        startup=PRINT_STARTUP,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA13


DIRLIST_BETA = bytes((i & 0xFF) for i in range(300))


def dirlist_fixtures(b, geom):
    b.volume = b"LISTVOL "
    b.root.add_file("ALPHA.DAT", b"ALPHA!")
    b.root.add_file("PROT.DAT", b"PROTECTED", attrs=1)
    b.root.add_file("BETA.TXT", DIRLIST_BETA)
    ssz = GEOMETRIES[geom][1]
    b.root.add_file("BIG.DAT", b"A" * (255 * ssz + 1))
    dira = b.root.add_dir("DIRA")
    dira.add_file("A.DAT", b"A")
    sub = dira.add_dir("SUB")
    sub.add_file("B.DAT", b"B")


def dirlist_expected(test_com, dos_data, geom):
    ssz = GEOMETRIES[geom][1]
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "ALPHA.DAT": b"ALPHA!",
        "PROT.DAT": b"PROTECTED",
        "BETA.TXT": DIRLIST_BETA,
        "BIG.DAT": b"A" * (255 * ssz + 1),
        "DIRA/A.DAT": b"A",
        "DIRA/SUB/B.DAT": b"B",
    }
    return files, {"DOS", "DIRA", "DIRA/SUB", "NEWDIR", "NEW8"}


TESTS_DEFS_EXTRA14 = [
    TestDef(
        name="dirlist",
        asm="test_dirlist.asm",
        geoms=STANDARD_GEOMS + LARGE_GEOMS,
        checkpoint_geoms=[],
        fixtures=dirlist_fixtures,
        expected=dirlist_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA14


CPRUN_BYTES = bytes.fromhex(
    # long segment $2000-$2004: INC $A2; JMP ($000A)
    "ffff00200420e6a26c0a00"
    # short segment $02E0-$02E1: RUN vector -> $2000
    "e002e1020020"
)
CPRUN_STARTUP = (
    b"LOAD D1:CPRUN.COM\x9b"
    b"RUN 2000\x9b"
    b"RUN\x9b"
    b"TEST\x9b"
)


def cprun_fixtures(b, geom):
    b.root.add_file("CPRUN.COM", CPRUN_BYTES)


def cprun_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": CPRUN_STARTUP,
        "TEST.COM": test_com,
        "CPRUN.COM": CPRUN_BYTES,
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA15 = [
    TestDef(
        name="cprun",
        asm="test_cprun.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=[],
        fixtures=cprun_fixtures,
        expected=cprun_expected,
        startup=CPRUN_STARTUP,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA15


CLI_BASERR_STARTUP = b"BASIC BAD\x9b"


def clierrbas_fixtures(b, geom):
    b.root.add_file("README.TXT", CLI_README)


def clierrbas_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": CLI_BASERR_STARTUP,
        "TEST.COM": test_com,
        "README.TXT": CLI_README,
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA16 = [
    TestDef(
        name="clierrbas",
        asm="test_cli.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=[],
        fixtures=clierrbas_fixtures,
        expected=clierrbas_expected,
        startup=CLI_BASERR_STARTUP,
        stdin_data=b"TEST\n",
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA16


def warm_fixtures(b, geom):
    test_node = next(ch for ch in b.root.entries
                     if ch.name == atrfs.atari_name("TEST.COM"))
    b.root.add_file("TEST2.COM", test_node.content)
    b.root.add_file("MARKER.DAT", b"POST")
    b.root.add_dir("SUB")


def warm_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST2\x9b",
        "TEST.COM": test_com,
        "TEST2.COM": test_com,
        "MARKER.DAT": b"POST",
        "STAGE2.DAT": b"S2",
        "AFTER.DAT": b"OK",
    }
    return files, {"DOS", "SUB"}


TESTS_DEFS_EXTRA17 = [
    TestDef(
        name="warm",
        asm="test_warm.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=[],
        fixtures=warm_fixtures,
        expected=warm_expected,
        stdin_data=b"-STARTUP\n",
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA17


CAR_STARTUP = b"CAR\x9bTEST\x9b"


def car_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": CAR_STARTUP,
        "TEST.COM": test_com,
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA18 = [
    TestDef(
        name="car",
        asm="test_car.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=[],
        expected=car_expected,
        startup=CAR_STARTUP,
        cart_asm="test_car_cart.asm",
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA18


def ciostat_fixtures(b, geom):
    b.root.add_file("F1.DAT", b"HELLO")


def ciostat_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "F1.DAT": b"HELLO",
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA19 = [
    TestDef(
        name="ciostat",
        asm="test_ciostat.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=[],
        fixtures=ciostat_fixtures,
        expected=ciostat_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA19


def raw_atr_image(sec_count, sector1=b"", dos2=False):
    img = atrfs.AtrImage(bytearray(16), 128, sec_count,
                         [bytearray(128) for _ in range(sec_count)], True)
    if sector1:
        n = min(len(sector1), 128)
        img.sectors[0][:n] = sector1[:n]
    if dos2:
        # Minimal DOS 2.x boot sector (byte 7 is boot code, not $80)
        boot = bytearray(128)
        boot[0] = 0
        boot[1] = 3
        boot[2] = 0
        boot[3] = 7
        boot[7] = 0x14
        img.sectors[0][:] = boot
        # DOS 2 VTOC at sector 360 and empty directory at sector 361
        vtoc = img.sectors[359]
        vtoc[0] = 2
        if sec_count >= 720:
            vtoc[1] = 0xC3
            vtoc[2] = 0x02
            vtoc[3] = 0xCD
            vtoc[4] = 0x02
    return img.to_bytes()


def badfmt_raw(unit, geom):
    if unit == 2:
        # unformatted 720x128 disk
        return raw_atr_image(720)
    if unit == 3:
        # DOS 2.0 formatted 720x128 disk
        return raw_atr_image(720, dos2=True)
    if unit == 4:
        # DOS 2.5 formatted 1040x128 disk
        return raw_atr_image(1040, dos2=True)
    if unit == 8:
        # SpartaDOS 1.x format version ($11) with $80 signature
        boot = bytearray(128)
        boot[7] = 0x80
        boot[32] = 0x11
        return raw_atr_image(720, bytes(boot))
    return None


def badfmt_expected(test_com, dos_data, slot_geoms):
    return {
        1: ({
            "DOS/XBW14D.DOS": dos_data,
            "STARTUP.BAT": b"TEST\x9b",
            "TEST.COM": test_com,
            "AFTER.DAT": b"OK",
        }, {"DOS"}),
    }


TESTS_DEFS_EXTRA20 = [
    TestDef(
        name="badfmt",
        asm="test_badfmt.asm",
        geoms=[],
        checkpoint_geoms=[],
        slot_geoms=[(1, "sd"), (2, "sd"), (3, "sd"), (4, "sd"), (8, "sd")],
        slot_raw_fixtures=badfmt_raw,
        raw_units={2, 3, 4, 8},
        slot_expected=badfmt_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA20


def edge_fixtures(b, geom):
    dos = next(ch for ch in b.root.entries
               if ch.name == atrfs.atari_name("DOS"))
    dos.add_file("FALLBACK.DAT", b"FALLBACK")
    b.root.add_file("F1.DAT", b"HELLO")
    b.root.add_dir("PDIR", attrs=1)


def edge_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "DOS/FALLBACK.DAT": b"FALLBACK",
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "F1.DAT": b"HELLO",
        "WO.DAT": b"",
    }
    return files, {"DOS", "PDIR"}


TESTS_DEFS_EXTRA21 = [
    TestDef(
        name="edge",
        asm="test_edge.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=[],
        fixtures=edge_fixtures,
        expected=edge_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA21


def eof_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "HCOPY.TXT": b"",
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA22 = [
    TestDef(
        name="eof",
        asm="test_eof.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=[],
        expected=eof_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA22


def bigwrite_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": b"TEST\x9b",
        "TEST.COM": test_com,
        "BIGF.DAT": atrfs.pattern_bytes(65536, 0x33),
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA23 = [
    TestDef(
        name="bigwrite",
        asm="test_bigwrite.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=[],
        expected=bigwrite_expected,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA23


CLI2_STARTUP = b"-NOPE\x9b"


def cli2_fixtures(b, geom):
    b.root.add_file("README.TXT", CLI_README)


def cli2_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": CLI2_STARTUP,
        "TEST.COM": test_com,
        "README.TXT": CLI_README,
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA24 = [
    TestDef(
        name="cli2",
        asm="test_cli.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=[],
        fixtures=cli2_fixtures,
        expected=cli2_expected,
        startup=CLI2_STARTUP,
        stdin_data=b"D1:\nBASIC ON\nBASIC OFF\nTEST\n",
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA24


CLOCK_STARTUP = b"CLOCK ON\x9bTEST\x9bCLOCK OFF\x9bTEST\x9b"


def clock_fixtures(b, geom):
    b.root.add_file("CLOCK.COM",
                    (ROOT / "build/disk/dos/clock.com").read_bytes())


def clock_expected(test_com, dos_data, geom):
    files = {
        "DOS/XBW14D.DOS": dos_data,
        "STARTUP.BAT": CLOCK_STARTUP,
        "TEST.COM": test_com,
        "CLOCK.COM": (ROOT / "build/disk/dos/clock.com").read_bytes(),
    }
    return files, {"DOS"}


TESTS_DEFS_EXTRA25 = [
    TestDef(
        name="clock",
        asm="test_clock.asm",
        geoms=["sd", "dd"],
        checkpoint_geoms=[],
        fixtures=clock_fixtures,
        expected=clock_expected,
        startup=CLOCK_STARTUP,
    ),
]
TESTS_DEFS += TESTS_DEFS_EXTRA25


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mads", default=os.environ.get("MADS", "mads"))
    ap.add_argument("--mkatr", default=os.environ.get("MKATR", "mkatr"))
    default_sim = os.environ.get("ATARISIM")
    if not default_sim:
        local = ROOT.parent / "mini65-work" / "build" / "atarisim"
        default_sim = str(local) if local.exists() else "atarisim"
    ap.add_argument("--atarisim", default=default_sim)
    ap.add_argument("--build-dir", default=str(ROOT / "build/tests"))
    ap.add_argument("--filter", default="")
    ap.add_argument("--timeout", type=float, default=60)
    ap.add_argument("--profile", action="store_true",
                    help="accumulate atarisim profile in build-dir")
    ap.add_argument("--list", action="store_true")
    args = ap.parse_args()

    suite = Suite(args)
    suite.fail = False
    selected = [t for t in TESTS_DEFS if args.filter in t.name]
    if args.list:
        for t in selected:
            print(f"{t.name}: geoms={','.join(t.geoms)}")
        return 0
    for t in selected:
        suite.run_test(t)
    if args.profile and suite.profile_txt.exists():
        print(f"profile: {suite.profile_txt}")
    return 1 if suite.fail else 0


if __name__ == "__main__":
    raise SystemExit(main())
