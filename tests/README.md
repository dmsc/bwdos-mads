BW-DOS testsuite
================

This directory contains an automated test suite for BW-DOS, running under
`atarisim` (mini65-sim).  Tests are small MADS 6502 programs that boot BW-DOS
from a test ATR image, execute through the real DOS/CIO/XIO code paths, and
report `TEST:PASS` / `TEST:FAIL ...` on E: before ending with `BRK`.

The host side independently builds test images and verifies the complete
SpartaDOS/BW-DOS filesystem after each run.

Requirements
------------

- `mads` (the tests assemble with both MADS 2.1.5 and 2.1.8)
- `mkatr` (used to create boot-code templates for the image builder)
- an `atarisim` with repeatable `-I` / explicit `D<n>=` slots, `-W` write-back,
  D1..D15 slots and RespeQt RCl `$46/$94` disk swapping. Locally this is
  usually `../mini65-work/build/atarisim`.
  `tests/patches/mini65-multidisk.patch` contains the mini65-sim source patch
  against commit `ff22ff4c850905173c89466a6ca0f844e80fcc90`; the CI workflow
  clones and builds that patched emulator until the mini65 changes are merged
  upstream.

Running
-------

From the repository root:

```sh
make test                           # build DOS and run the testsuite
make profile                        # run tests, accumulate profile, coverage
make test ATARISIM=/path/to/atarisim
make test MADS=./mads MKATR=mkatr/mkatr ATARISIM=mini65/build/atarisim
```

Or directly:

```sh
python3 tests/run_tests.py --filter files --atarisim ../mini65-work/build/atarisim
python3 tests/run_tests.py --list
python3 tests/run_tests.py --profile
python3 tests/profile_coverage.py
```

`build/tests/` holds generated ATR snapshots and logs; successful runs clean
up their individual run directories.  Failing runs keep the ATR image and
stdout/stderr under `build/tests/runs/<test>/`.

Harness layout
--------------

- `common/testlib.inc` — CIO/XIO helpers, assertions, deterministic pattern
  generator, checkpoints, PASS/FAIL reporting.
- `atrfs.py` — ATR reader/writer, bootable SpartaDOS/BW-DOS image builder
  (including high-sector fixture placement), and independent filesystem
  verifier.  The verifier checks superblock fields, bitmap/free counts,
  reserved sectors, map chains, data-sector ownership, directory pseudo
  entries/parent links, 23-byte entries crossing sector boundaries, erased
  slots, and expected file contents.
- `run_tests.py` — builds test images with `mkatr` boot templates, compiles
  each test with MADS, runs `atarisim -W` (plus `-C` for the CART cartridge
  test), verifies output and all resulting ATR images (raw slot fixtures can
  be byte-compared instead), and runs checkpoint prefixes (`STOP_AFTER=N`)
  to check filesystem consistency after every mutation.
- `profile_coverage.py` — summarizes the accumulated atarisim profile against
  the DOS listing and labels.

Test programs
-------------

| Test | Coverage |
|---|---|
| `test_files.asm` | Create/write/read/EOF, truncate, append, update mode, POINT/NOTE/GETLEN, delete, error paths |
| `test_sizes.asm` | Sector-size and map-chain boundary files, multi-map file creation/read/truncate/delete |
| `test_dirs.asm` | MD/RD/CD, nested paths, per-drive cwd, directory expansion across sectors, error codes |
| `test_channels.asm` | Concurrent IOCB channels for read/write/append/directory, independent file positions, FCB limit/reopen |
| `test_multidisk.asm` | D1–D4 mixed geometries, interleaved I/O across drives, same names, per-drive cwd, SIO status/timeout |
| `test_limits.asm` | Disk-full write failure and recovery, large filler deletion, post-failure allocation |
| `test_highsectors.asm` | Fixture files/maps near the end of the disk, high-sector bitmap access, in-place update and delete |
| `test_meta.asm` | Rename, protect/unprotect, protected read/write/delete error behavior |
| `test_dirfull.asm` | Maximum directory full (`DIRFLL`), erased-slot reuse |
| `test_swap.asm` | Disk-change checks on OPEN via RespeQt RCl `$46/$94` (all files closed): different/same-volume IDs, geometry changes, empty slots, write-back isolation |
| `test_cli.asm` | Command processor/batch/utility coverage: comments, leading spaces, MD/CD/TYPE/MAN/DIR/DIRS, `D:` prefix, nested `-SUB` batch, `PAUSE.COM`, batch EOF and error path (`BADCMD`), CP `PRINT` HardCopy start/stop (`print`), and invalid `BASIC` parameter error recovery (`clierrbas`) |
| `test_api.asm` | Page 7 header/vectors, COMTAB fields, CONVDC, default no-op GETTD/SETTD vectors, fake GETTD hook, TDOVER/ODATER/OTIMER timestamps on create and write-close, read-only close, CRNAME, XIO 40 LOAD/RUN with INIT/RUN vectors, direct DIVIO/XDIVIO HardCopy, XIO 47 CHKDSK fields/free-space accounting including sequence update on in-place writes, POINT errors, invalid XIO/open modes, wildcard exclusion, filename `/A` append, and FEXIST |
| `test_dirlist.asm` | Mode 6 directory listings (short `DIRS` and long `DIR` formats), single-listing limit, direct directory access via `aux+16` path and `aux+32` filename, `POINT 0` pseudo-entry metadata, directory creation by direct open, relative `<` parent path with CWD, and big-file sector-count round-up wrap |
| `test_cprun.asm` | CP `LOAD` command, `RUN address` hex parsing, and `RUN` without parameter via `RUNLOC` |
| `test_car.asm` | CP `CAR` command with a minimal 8K CART cartridge (`test_car_cart.asm`): cartridge START marker, ROM signature/flags and return to CP |
| `test_ciostat.asm` | CIO STATUS (`ICCOM=13`) on closed/open disk IOCBs (`DSTAT`/internal XIO 41/`STAT`), missing-file behavior, and direct XIO 41 rejection (`DINVCM`) |
| `test_badfmt.asm` | Non-formatted, DOS 2.0, DOS 2.5 and old SpartaDOS-version disk fixtures: `OPEN` failures return `DSKFMT` (`BGNOPNE`), raw images unchanged, D1 still usable |
| `test_edge.asm` | Page 7 `$70C JMP SIO`, `D:...` colon-at-1 filenames, `DOS` directory read fallback, D5 `INDEV`, protected-directory `DELDIR` `FNMSMT`, direct open of protected directory for update (`FNMSMT`) and read-only access, FMS read/write permission errors, HardCopy `K:` abort/disable path |
| `test_eof.asm` | HardCopy active + batch stopped: E: GETCHR EOF through EGET wrapper (`0D0C`) and clean `XDIVIO` shutdown |
| `test_bigwrite.asm` | 64 KiB sequential file write crossing the 24-bit file-position carry (`FCBPOS+2`) |
| `test_warm.asm` | Simulated XL OS `WARMSV` setup (page 0/2/3 clear, HATABS defaults, PUPBT/margins, `CIOINV` and `E:` IOCB0 reopen), `DOSINI` warm-reset path (`RESET`/`RINIT`/`CMTAD`/`RESINI`), rewriting `STARTUP.BAT` to load `TEST2.COM`, restored root CWD, `HATABS`/IOCB state, and post-reset file I/O |
| `test_clock.asm` | `CLOCK.SYS` install/remove via startup batch: vector replacement/restoration, MEMLO change/restore, and timestamped file creation with the clock driver installed |

Geometries covered:

- Standard: 720×128, 1040×128, 720×256, 1440×256.
- Large real sizes: 65535×128, 65535×256.
- Bitmap boundary sizes: 1023×128, 1024×128, 2047×256, 2048×256,
  4095×256, 4096×256.

Profiles
--------

`make profile` accumulates profiling data across all normal (non-checkpoint)
runs using atarisim's `-P`/`-p` options:

- `build/tests/atarisim-profile.bin` — binary profile accumulator.
- `build/tests/atarisim-profile.prof` — final cumulative text profile with
  labels from `build/lst/xbw14d.lab` and branch/cross-page annotations.
- `build/tests/profile-coverage.txt` — instruction/label coverage summary and
  uncovered code candidates derived from the DOS listing.

Future work: utilities
----------------------

The current suite covers the resident DOS/FMS, command processor internals,
programmer/FMS APIs, directory formats, batch and `PAUSE.COM`/`PRINT`
paths (accumulated installed resident DOS code coverage is **100.0%**,
1761/1761 instruction slots and 442/442 code labels; boot-only
relocation/startup code above SMEMLO is excluded).  Future versions should exercise more
external utilities in `utils/` in two ways:

1. Booted under BW-DOS on a test ATR and invoked through the command
   processor / `STARTUP.BAT`, inspecting the resulting filesystem and output.
2. Where supported, run directly under atarisim's integrated DOS (`-R
   <hostdir>`) against a host directory tree, which is faster and tests
   utility logic independently of SIO/ATR handling.

Some utilities will remain BW-DOS-image-only (raw SIO tools such as FORMAT,
or paths depending on unimplemented integrated-DOS features such as
directory reading); those limitations should be documented per utility.
