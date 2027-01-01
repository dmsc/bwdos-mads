#!/usr/bin/env python3
"""ATR and SpartaDOS/BW-DOS filesystem builder and verifier for tests."""

from __future__ import annotations

import struct
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable, Iterable


class FsError(Exception):
    pass


def le16(buf: bytes, off: int) -> int:
    return buf[off] | (buf[off + 1] << 8)


def le24(buf: bytes, off: int) -> int:
    return buf[off] | (buf[off + 1] << 8) | (buf[off + 2] << 16)


def put16(buf: bytearray, off: int, val: int) -> None:
    buf[off] = val & 0xFF
    buf[off + 1] = (val >> 8) & 0xFF


def put24(buf: bytearray, off: int, val: int) -> None:
    buf[off] = val & 0xFF
    buf[off + 1] = (val >> 8) & 0xFF
    buf[off + 2] = (val >> 16) & 0xFF


def atr_image_size(nsec: int, ssz: int) -> int:
    first = min(nsec, 3)
    return nsec * ssz - first * (ssz - 128)


class AtrImage:
    def __init__(self, header: bytes, sec_size: int, sec_count: int,
                 sectors: list[bytearray], first_short: bool):
        self.header = bytearray(header)
        self.sec_size = sec_size
        self.sec_count = sec_count
        self.sectors = sectors
        self.first_short = first_short

    @classmethod
    def from_bytes(cls, data: bytes) -> "AtrImage":
        if len(data) < 16:
            raise FsError("ATR shorter than header")
        hdr = data[:16]
        if hdr[0] != 0x96 or hdr[1] != 0x02:
            raise FsError("not an ATR image")
        ssz = hdr[4] | (hdr[5] << 8)
        if ssz not in (128, 256):
            raise FsError(f"unsupported sector size {ssz}")
        isz = (hdr[2] << 4) | (hdr[3] << 12) | (hdr[6] << 20)
        if ssz == 256 and isz < 3 * 128:
            if isz == 0 or isz % 128:
                raise FsError("invalid ATR size")
            first_short = True
            nsec = isz // 128
        else:
            pad = 0 if isz % ssz == 0 else (ssz - 128) * 3
            first_short = pad != 0
            nsec = (isz + pad) // ssz
        first_sectors = min(nsec, 3)
        content_size = nsec * ssz - (first_sectors * (ssz - 128) if first_short else 0)
        if isz >= 0x1000000 or nsec == 0 or content_size != isz:
            raise FsError(f"invalid ATR size {isz}")
        sectors = []
        pos = 16
        for i in range(nsec):
            ln = 128 if (i < 3 and first_short) else ssz
            if pos + ln > len(data):
                raise FsError(f"ATR truncated at sector {i + 1}")
            sec = bytearray(ssz)
            sec[:ln] = data[pos:pos + ln]
            pos += ln
            sectors.append(sec)
        if pos != len(data):
            raise FsError("ATR has trailing data")
        return cls(hdr, ssz, nsec, sectors, first_short)

    @classmethod
    def load(cls, path: str | Path) -> "AtrImage":
        return cls.from_bytes(Path(path).read_bytes())

    def to_bytes(self) -> bytes:
        hdr = bytearray(self.header)
        compact = self.sec_size == 256 and not self.first_short
        # If tail bytes of sectors 1..3 are all zero, keep the compact ATR
        # layout (as written by mkatr and by the simulator write-back).
        if self.sec_size == 256:
            padded_first = any(
                any(b != 0 for b in self.sectors[i][128:])
                for i in range(min(3, self.sec_count))
            )
            compact = not padded_first
            csize = atr_image_size(self.sec_count, self.sec_size) if compact else self.sec_count * self.sec_size
        else:
            compact = True
            csize = self.sec_count * self.sec_size
        if compact:
            paragraphs = csize >> 4
            hdr[0] = 0x96
            hdr[1] = 0x02
            hdr[2] = paragraphs & 0xFF
            hdr[3] = (paragraphs >> 8) & 0xFF
            hdr[4] = self.sec_size & 0xFF
            hdr[5] = (self.sec_size >> 8) & 0xFF
            hdr[6] = (paragraphs >> 16) & 0xFF
        out = bytearray(hdr)
        for i, sec in enumerate(self.sectors):
            if i < 3 and compact:
                out += sec[:128]
            else:
                out += sec[:self.sec_size]
        return bytes(out)

    def save(self, path: str | Path) -> None:
        Path(path).write_bytes(self.to_bytes())


@dataclass
class Node:
    name: bytes  # 11 bytes, space padded
    is_dir: bool = False
    attrs: int = 0
    content: bytes = b""
    entries: list["Node"] = field(default_factory=list)
    parent: "Node | None" = None
    date: bytes = bytes((28, 11, 95))
    time: bytes = bytes((22, 14, 6))
    high: bool = False
    data_len: int = 0
    map_sectors: list[int] = field(default_factory=list)
    data_sectors: list[int] = field(default_factory=list)

    def add_dir(self, name: bytes | str, **kw) -> "Node":
        n = Node(atari_name(name), is_dir=True, parent=self, **kw)
        self.entries.append(n)
        return n

    def add_file(self, name: bytes | str, content: bytes, attrs: int = 0,
                 high: bool = False, **kw) -> "Node":
        n = Node(atari_name(name), is_dir=False, content=content, attrs=attrs,
                 parent=self, high=high, **kw)
        self.entries.append(n)
        return n


def atari_name(name: bytes | str) -> bytes:
    if isinstance(name, bytes):
        name = name.decode("ascii")
    if name == "MAIN":
        return pad_name("MAIN")
    if "." in name:
        base, ext = name.split(".", 1)
    else:
        base, ext = name, ""
    if len(base) > 8 or len(ext) > 3 or not base:
        raise FsError(f"invalid 8.3 filename: {name!r}")
    return (base.ljust(8) + ext.ljust(3)).encode("ascii")


def pad_name(name: bytes | str) -> bytes:
    if isinstance(name, str):
        name = name.encode("ascii")
    if len(name) > 11:
        raise FsError(f"filename too long: {name!r}")
    return name.ljust(11, b" ")


def pattern_byte(pos: int, seed: int) -> int:
    return (seed + (pos & 0xFF) + (((pos >> 8) & 0xFF) * 3)
            + (((pos >> 16) & 0xFF) * 5)) & 0xFF


def pattern_bytes(length: int, seed: int) -> bytes:
    return bytes(pattern_byte(i, seed) for i in range(length))


class SpartafsBuilder:
    """Build a bootable SpartaDOS/BW-DOS image with optional fixture files."""

    def __init__(self, sec_size: int, sec_count: int, boot_templates: dict[int, bytes],
                 volume: bytes = b"BWDSK"):
        if sec_size not in (128, 256):
            raise FsError("bad sector size")
        if not 3 <= sec_count <= 0xFFFF:
            raise FsError("bad sector count")
        self.ssz = sec_size
        self.nsec = sec_count
        self.volume = pad_name(volume)[:8]
        self.seq = 0
        self.random_id = 0
        self.boot_templates = boot_templates
        bitmap_bytes = (sec_count >> 3) + 1
        self.nbmp = (bitmap_bytes + sec_size - 1) // sec_size
        self.csec = 4 + self.nbmp
        if self.csec + 5 > sec_count:
            raise FsError("disk too small")
        self.used: set[int] = set()
        self.available: list[int] = list(range(self.csec, sec_count + 1))
        self.alloc_pos = 0
        self.high_pos = sec_count
        self.root = Node(b"MAIN       ", is_dir=True, date=bytes((28, 11, 95)))
        self.root.data_len = 23
        self.boot_node: Node | None = None
        self.cap = (sec_size - 4) // 2

    def _alloc(self, high: bool = False) -> int:
        if high:
            while self.high_pos >= self.csec:
                sec = self.high_pos
                self.high_pos -= 1
                if sec not in self.used:
                    self.used.add(sec)
                    return sec
        else:
            while self.alloc_pos < len(self.available):
                sec = self.available[self.alloc_pos]
                self.alloc_pos += 1
                if sec not in self.used and sec <= self.nsec:
                    self.used.add(sec)
                    return sec
        raise FsError("disk full while building fixture image")

    def _compute_lengths(self, node: Node) -> None:
        if node.is_dir:
            for ch in node.entries:
                self._compute_lengths(ch)
            node.data_len = 23 * (1 + len(node.entries))
        else:
            node.data_len = len(node.content)

    def _allocate_node(self, node: Node) -> None:
        if node.is_dir:
            for ch in node.entries:
                self._allocate_node(ch)
        ndata = (node.data_len + self.ssz - 1) // self.ssz if node.data_len else 0
        nmap = max(1, (ndata + self.cap - 1) // self.cap)
        node.map_sectors = [self._alloc(node.high) for _ in range(nmap)]
        node.data_sectors = [self._alloc(node.high) for _ in range(ndata)]

    def _serialize_dir(self, node: Node) -> bytes:
        buf = bytearray()
        pseudo = bytearray(23)
        pseudo[0] = 0x28
        parent_map = node.parent.map_sectors[0] if node.parent else 0
        put16(pseudo, 1, parent_map)
        put24(pseudo, 3, node.data_len)
        pseudo[6:17] = node.name
        pseudo[17:20] = node.date
        pseudo[20:23] = node.time
        buf += pseudo
        for ch in node.entries:
            e = bytearray(23)
            e[0] = 0x08 | (0x20 if ch.is_dir else 0) | ch.attrs
            put16(e, 1, ch.map_sectors[0])
            put24(e, 3, ch.data_len)
            e[6:17] = ch.name
            e[17:20] = ch.date
            e[20:23] = ch.time
            buf += e
        return bytes(buf)

    def _write_node(self, image: AtrImage, node: Node) -> None:
        if node.is_dir:
            for ch in node.entries:
                self._write_node(image, ch)
            raw = self._serialize_dir(node)
        else:
            raw = node.content
        # zero data sectors then fill
        for s in node.data_sectors:
            image.sectors[s - 1] = bytearray(self.ssz)
        for i, s in enumerate(node.data_sectors):
            chunk = raw[i * self.ssz:(i + 1) * self.ssz]
            image.sectors[s - 1][:len(chunk)] = chunk
        # map sectors
        for idx, ms in enumerate(node.map_sectors):
            m = bytearray(self.ssz)
            nxt = node.map_sectors[idx + 1] if idx + 1 < len(node.map_sectors) else 0
            prev = node.map_sectors[idx - 1] if idx > 0 else 0
            put16(m, 0, nxt)
            put16(m, 2, prev)
            start = idx * self.cap
            chunk = node.data_sectors[start:start + self.cap]
            for j, s in enumerate(chunk):
                put16(m, 4 + j * 2, s)
            image.sectors[ms - 1] = m

    def build(self) -> AtrImage:
        self._compute_lengths(self.root)
        self._allocate_node(self.root)
        if self.boot_node is None:
            # Find the boot file by walking the tree. Data-only fixture
            # disks need not have a boot file.
            self.boot_node = self._find_node(self.root, atari_name("XBW14D.DOS"))
        image = AtrImage(bytes(16), self.ssz, self.nsec,
                         [bytearray(self.ssz) for _ in range(self.nsec)], True)
        template = self.boot_templates[self.ssz]
        if len(template) != 384:
            raise FsError("bad boot template size")
        for i in range(3):
            image.sectors[i][:128] = template[i * 128:(i + 1) * 128]
        self._write_node(image, self.root)
        # Build bitmap and free count
        bitmap = bytearray(self.ssz * self.nbmp)
        free_count = 0
        for sec in range(1, self.nsec + 1):
            if sec >= self.csec and sec not in self.used:
                bitmap[sec >> 3] |= 0x80 >> (sec & 7)
                free_count += 1
        # Place bitmap contiguously from sector 4
        for i in range(self.nbmp):
            chunk = bitmap[i * self.ssz:(i + 1) * self.ssz]
            image.sectors[3 + i][:len(chunk)] = chunk
        # Patch superblock
        boot = image.sectors[0]
        boot[7] = 0x80
        put16(boot, 9, self.root.map_sectors[0])
        put16(boot, 11, self.nsec)
        put16(boot, 13, free_count)
        boot[15] = self.nbmp
        put16(boot, 16, 4)
        put16(boot, 18, self.csec)
        put16(boot, 20, self.csec)
        boot[22:30] = self.volume
        boot[30] = 0x28
        boot[31] = 128 if self.ssz == 128 else 0
        boot[32] = 0x20
        boot[33:38] = b"\x00" * 5
        boot[38] = self.seq & 0xFF
        boot[39] = self.random_id & 0xFF
        put16(boot, 40, self.boot_node.map_sectors[0] if self.boot_node else 0)
        return image

    def _find_node(self, node: Node, name: bytes) -> Node | None:
        for ch in node.entries:
            if ch.name == name:
                return ch
            if ch.is_dir:
                found = self._find_node(ch, name)
                if found is not None:
                    return found
        return None


def edges(bits: Iterable[int]) -> list[int]:
    return list(bits)


class FsVerifier:
    """Verify BW-DOS/SpartaDOS filesystem invariants on an ATR image."""

    def __init__(self, image: AtrImage):
        self.img = image
        self.ssz = image.sec_size
        self.nsec = image.sec_count
        self.boot = image.sectors[0]
        self.cap = (self.ssz - 4) // 2
        self.used_maps: dict[int, str] = {}
        self.used_data: dict[int, str] = {}
        self.files: dict[str, bytes] = {}
        self.dirs: set[str] = set()

    def fail(self, msg: str) -> None:
        raise FsError(msg)

    def verify(self) -> tuple[dict[str, bytes], set[str]]:
        img = self.img
        b = self.boot
        if len(b) < 64:
            self.fail("short boot sector")
        if b[7] != 0x80:
            self.fail(f"bad filesystem signature 0x{b[7]:02x}")
        root_map = le16(b, 9)
        total = le16(b, 11)
        free_count = le16(b, 13)
        nbmp = b[15]
        bmap = le16(b, 16)
        csec = le16(b, 18)
        expected_sz = 128 if self.ssz == 128 else 0
        if b[31] != expected_sz:
            self.fail(f"sector-size flag {b[31]} != {expected_sz}")
        if total != self.nsec:
            self.fail(f"superblock total {total} != {self.nsec}")
        bitmap_bytes = (self.nsec >> 3) + 1
        exp_nbmp = (bitmap_bytes + self.ssz - 1) // self.ssz
        if nbmp != exp_nbmp:
            self.fail(f"nbmp {nbmp} != expected {exp_nbmp}")
        if bmap != 4:
            self.fail(f"bitmap start {bmap} != 4")
        csec = 4 + nbmp
        self.csec = csec
        if not (csec <= root_map <= self.nsec):
            self.fail(f"root map sector {root_map} out of range")
        # Check hints are in plausible range (implementation may use 0..nsec)
        for off in (18, 20):
            val = le16(b, off)
            if not (0 <= val <= self.nsec + 1):
                self.fail(f"hint at offset {off} = {val} out of range")
        # Validate bitmap
        bitmap = bytearray()
        for i in range(nbmp):
            bitmap += img.sectors[3 + i]
        # No free bits for reserved sectors or beyond disk
        for sec in range(1, csec):
            if bitmap[sec >> 3] & (0x80 >> (sec & 7)):
                self.fail(f"reserved sector {sec} marked free")
        for sec in range(self.nsec + 1, nbmp * self.ssz * 8):
            if bitmap[sec >> 3] & (0x80 >> (sec & 7)):
                self.fail(f"sector {sec} beyond disk marked free")
        # Traverse root directory
        self._walk_dir(root_map, "", parent_map=0, is_root=True)
        # Validate bitmap against referenced sectors
        for sec in range(csec, self.nsec + 1):
            is_free = bool(bitmap[sec >> 3] & (0x80 >> (sec & 7)))
            ref_m = self.used_maps.get(sec)
            ref_d = self.used_data.get(sec)
            if ref_m is not None and ref_d is not None:
                self.fail(f"sector {sec} used as both map and data")
            ref = ref_m if ref_m is not None else ref_d
            if ref is not None and is_free:
                self.fail(f"referenced sector {sec} ({ref}) marked free")
            if ref is None and not is_free:
                self.fail(f"allocated orphan sector {sec}")
        actual_free = sum(
            1 for sec in range(csec, self.nsec + 1)
            if bitmap[sec >> 3] & (0x80 >> (sec & 7))
        )
        if free_count != actual_free:
            self.fail(f"superblock free count {free_count} != bitmap {actual_free}")
        return self.files, self.dirs

    def _map_chain(self, map_sector: int, owner: str) -> list[int]:
        """Traverse a map chain and return all data sectors in order."""
        maps: list[int] = []
        data: list[int] = []
        prev = 0
        seen: set[int] = set()
        ms = map_sector
        while ms:
            if ms in seen:
                self.fail(f"cycle in map chain of {owner} at sector {ms}")
            seen.add(ms)
            if not (self.csec <= ms <= self.nsec):
                self.fail(f"{owner}: map sector {ms} out of range")
            if ms in self.used_maps:
                self.fail(f"{owner}: map sector {ms} already used by {self.used_maps[ms]}")
            if ms in self.used_data:
                self.fail(f"{owner}: map sector {ms} already used as data by {self.used_data[ms]}")
            self.used_maps[ms] = owner
            maps.append(ms)
            m = self.img.sectors[ms - 1]
            nxt = le16(m, 0)
            prv = le16(m, 2)
            if prv != prev:
                self.fail(f"{owner}: map sector {ms} prev {prv} != {prev}")
            prev = ms
            zero_seen = False
            for off in range(4, self.ssz, 2):
                sec = le16(m, off)
                if sec == 0:
                    zero_seen = True
                    continue
                if zero_seen:
                    self.fail(f"{owner}: nonzero map entry after zero in sector {ms}")
                if not (self.csec <= sec <= self.nsec):
                    self.fail(f"{owner}: data sector {sec} out of range")
                if sec in self.used_data:
                    self.fail(f"{owner}: data sector {sec} already used by {self.used_data[sec]}")
                if sec in self.used_maps:
                    self.fail(f"{owner}: data sector {sec} already used as map by {self.used_maps[sec]}")
                self.used_data[sec] = owner
                data.append(sec)
            ms = nxt
        return data

    def _read_file(self, map_sector: int, size: int, path: str) -> bytes:
        data_secs = self._map_chain(map_sector, path)
        need = (size + self.ssz - 1) // self.ssz if size else 0
        if len(data_secs) != need:
            self.fail(f"{path}: map has {len(data_secs)} data sectors, size {size} needs {need}")
        raw = b"".join(bytes(self.img.sectors[s - 1]) for s in data_secs)
        return raw[:size]

    def _walk_dir(self, map_sector: int, path: str, parent_map: int, is_root: bool) -> None:
        data_secs = self._map_chain(map_sector, path or "/")
        raw = b"".join(bytes(self.img.sectors[s - 1]) for s in data_secs)
        if len(raw) < 23:
            self.fail(f"{path or '/'}: directory too small")
        pseudo = raw[:23]
        flags = pseudo[0]
        if flags & 0x10 or (flags & 0x08) == 0 or (flags & 0x20) == 0:
            self.fail(f"{path or '/'}: bad directory pseudo-entry flags 0x{flags:02x}")
        pparent = le16(pseudo, 1)
        if pparent != parent_map:
            self.fail(f"{path or '/'}: parent map {pparent} != {parent_map}")
        dsize = le24(pseudo, 3)
        if dsize < 23 or dsize % 23 != 0:
            self.fail(f"{path or '/'}: bad directory size {dsize}")
        if dsize > len(raw):
            self.fail(f"{path or '/'}: directory size {dsize} > data {len(raw)}")
        dname = pseudo[6:17]
        if is_root and dname != b"MAIN       ":
            self.fail(f"root pseudo name {dname!r}")
        # BW-DOS may leave the directory entry size field one entry behind
        # when appending entries; parse the actual data stream until the
        # first unused (flags == 0) entry and verify sector allocation from
        # that actual length.
        active_names: set[bytes] = set()
        actual_end = 23
        zero_seen = False
        for off in range(23, len(raw), 23):
            e = raw[off:off + 23]
            if len(e) < 23:
                break
            ef = e[0]
            if ef == 0:
                zero_seen = True
                continue
            if zero_seen:
                self.fail(f"{path or '/'}: entry after zero slot at offset {off}")
            actual_end = off + 23
            if ef & 0x10:
                # erased entry
                continue
            if (ef & 0x08) == 0:
                continue
            name = e[6:17]
            if name in active_names:
                self.fail(f"{path or '/'}: duplicate active name {name!r}")
            active_names.add(name)
            for c in name:
                if not (c == 0x20 or 0x30 <= c <= 0x39 or 0x41 <= c <= 0x5A):
                    self.fail(f"{path or '/'}: invalid filename {name!r}")
            if name.strip(b" ") == b"":
                self.fail(f"{path or '/'}: empty filename")
            fmap = le16(e, 1)
            fsize = le24(e, 3)
            fname = name.decode("ascii").rstrip()
            # Convert 8.3 Atari name to "NAME.EXT" for readable paths
            base = name[:8].decode("ascii").rstrip()
            ext = name[8:11].decode("ascii").rstrip()
            if ext:
                display = f"{base}.{ext}"
            else:
                display = base
            child_path = f"{path}/{display}" if path else display
            if ef & 0x20:
                self.dirs.add(child_path)
                # Check directory entry size matches child pseudo-entry
                before_files = set(self.files)
                before_dirs = set(self.dirs)
                self._walk_dir(fmap, child_path, parent_map=map_sector, is_root=False)
                # validate pseudo name matches entry name via child data
                child_map_data = self.img.sectors[fmap - 1]
                # get first data sector of child by re-walking maps is not
                # necessary; verify pseudo entry directly:
                child_raw = self._read_dir_raw(fmap)
                if child_raw[6:17] != name:
                    self.fail(f"{child_path}: pseudo name {child_raw[6:17]!r} != {name!r}")
                child_dir_size = le24(child_raw, 3)
                if fsize not in (0, child_dir_size):
                    self.fail(f"{child_path}: entry size {fsize} != directory size {child_dir_size}")
            else:
                content = self._read_file(fmap, fsize, child_path)
                self.files[child_path] = content
        need = (actual_end + self.ssz - 1) // self.ssz
        if len(data_secs) != need:
            self.fail(f"{path or '/'}: directory map has {len(data_secs)} sectors, needs {need}")

    def _read_dir_raw(self, map_sector: int) -> bytes:
        # Read directory data without marking sectors again. This is only
        # called after _walk_dir already validated the child directory.
        ms = map_sector
        data = []
        while ms:
            m = self.img.sectors[ms - 1]
            for off in range(4, self.ssz, 2):
                s = le16(m, off)
                if s:
                    data.append(s)
            ms = le16(m, 0)
        raw = b"".join(bytes(self.img.sectors[s - 1]) for s in data)
        if len(raw) < 23:
            self.fail("short directory")
        return raw


def verify_image(path_or_image: str | Path | AtrImage) -> tuple[dict[str, bytes], set[str], AtrImage]:
    img = path_or_image if isinstance(path_or_image, AtrImage) else AtrImage.load(path_or_image)
    files, dirs = FsVerifier(img).verify()
    return files, dirs, img
