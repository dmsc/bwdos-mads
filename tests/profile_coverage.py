#!/usr/bin/env python3
"""Summarize accumulated atarisim profile coverage for the BW-DOS binary."""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path


def parse_profile(path: Path):
    addrs: set[int] = set()
    never_taken = 0
    total_lines = 0
    for line in path.read_text(errors="replace").splitlines():
        m = re.match(r"\s*\d+\s+[0-9A-Fa-f]{2}:([0-9A-Fa-f]{4})\s", line)
        if m:
            total_lines += 1
            addrs.add(int(m.group(1), 16))
            if "(never taken)" in line:
                never_taken += 1
    return addrs, never_taken, total_lines


def parse_listing(path: Path):
    # Return address -> (bytes, source) for executable instruction lines.
    skip_words = {
        "DTA", "EQU", "ORG", "ICL", "ERT", "DS", "MACRO", "MEND",
        "UC", "UCE", "UCS", "UCSE", "UCALL", "UCALLE", "EOL",
        "BIT3", "BIT2", "INX", "JSRS", "LDSTA", "LDXY", "DSTA",
    }
    ins: dict[int, str] = {}
    pat = re.compile(r"^\s*\d+\s+([0-9A-F]{4})\s+([0-9A-F]{2}(?: [0-9A-F]{2})*)\s+(.*)$")
    for line in path.read_text(errors="replace").splitlines():
        m = pat.match(line)
        if not m:
            continue
        addr = int(m.group(1), 16)
        src = m.group(3).strip()
        # Strip leading comment marker and whitespace.
        if not src:
            continue
        # Source line often starts with a label followed by the mnemonic.
        parts = src.split()
        if not parts:
            continue
        first = parts[0]
        if first.startswith("*") or first.startswith(";"):
            continue
        if first in skip_words:
            continue
        # Labels at column 0 show up as "LABEL MNEMONIC"; if only an EQU/DTA
        # followed, skip.
        if "EQU" in parts or "DTA" in parts:
            continue
        if len(parts) >= 2 and parts[1] in skip_words:
            continue
        if not re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", first):
            continue
        ins[addr] = src
    return ins


def parse_labels(path: Path):
    labels: list[tuple[int, str]] = []
    pat = re.compile(r"^\s*[0-9A-Fa-f]{2}\s+([0-9A-Fa-f]{4})\s+(\S+)")
    for line in path.read_text(errors="replace").splitlines():
        m = pat.match(line)
        if m:
            labels.append((int(m.group(1), 16), m.group(2)))
    return labels


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--profile", default="build/tests/atarisim-profile.prof")
    ap.add_argument("--lst", default="build/lst/xbw14d.lst")
    ap.add_argument("--lab", default="build/lst/xbw14d.lab")
    ap.add_argument("--out", default="build/tests/profile-coverage.txt")
    args = ap.parse_args()

    prof = Path(args.profile)
    if not prof.exists():
        print(f"profile not found: {prof}", file=sys.stderr)
        return 1
    addrs, never, nlines = parse_profile(prof)
    ins = parse_listing(Path(args.lst))
    labels = parse_labels(Path(args.lab))
    # Only consider installed DOS resident code below SMEMLO.  Boot-only
    # relocation/startup code at or above SMEMLO runs before relocation from
    # temporary high memory and is not part of the installed resident DOS.
    smemlo = next((a for a, n in labels if n == "SMEMLO"), 0x1E9D)
    code = {a: s for a, s in ins.items() if 0x700 <= a < smemlo}
    covered = sorted(a for a in code if a in addrs)
    uncovered = sorted(a for a in code if a not in addrs)
    pct = 100.0 * len(covered) / len(code) if code else 0.0
    code_labels = [(a, n) for a, n in labels if 0x700 <= a < smemlo and a in code]
    cov_labels = [(a, n) for a, n in code_labels if a in addrs]
    uncov_labels = [(a, n) for a, n in code_labels if a not in addrs]

    lines = []
    lines.append(f"Profile: {prof}")
    lines.append(f"Executed instructions in profile: {len(addrs)} (lines {nlines})")
    lines.append(f"Resident DOS code range: $0700..${smemlo - 1:04X} (SMEMLO=${smemlo:04X})")
    lines.append(f"DOS code instructions (listing): {len(code)}")
    lines.append(f"Covered: {len(covered)} ({pct:.1f}%), uncovered: {len(uncovered)}")
    lines.append(f"Never-taken branches in profile: {never}")
    lines.append(f"Code labels covered: {len(cov_labels)}/{len(code_labels)}")
    if uncov_labels:
        lines.append("")
        lines.append("Uncovered code labels:")
        for addr, name in uncov_labels[:80]:
            lines.append(f"  {addr:04X} {name}")
        if len(uncov_labels) > 80:
            lines.append(f"  ... {len(uncov_labels) - 80} more")
    if uncovered:
        lines.append("")
        lines.append("Uncovered instruction addresses (first 80):")
        for addr in uncovered[:80]:
            lines.append(f"  {addr:04X} {code[addr]}")
    # Append atarisim totals footer (last non-empty lines).
    tail = [l for l in prof.read_text(errors="replace").splitlines()
            if l.startswith("---------")]
    if tail:
        lines.append("")
        lines.extend(tail)
    report = "\n".join(lines) + "\n"
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(report)
    print(report)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
