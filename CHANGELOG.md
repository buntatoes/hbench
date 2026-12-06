# Changelog

All notable changes and recorded benchmark samples for `hbench` are documented in this file.

## [0.1.0] - 2026-12-06

### Added
- Initial 10-benchmark cross-language suite comparing **H** (`.hln`), **C**, **D**, and **V** with mandatory deterministic `RESULT=` parity verification:
  - `01_sieve` — Odd-only bit-packed Sieve of Eratosthenes (`N = 100,000,000`)
  - `02_nbody` — 5-body gravitational N-body simulation (`20,000,000` steps)
  - `03_matmul` — Dense `512x512` `f64` `i-k-j` matrix multiplication
  - `04_mandelbrot` — `2048x2048` Mandelbrot fractal (`max_iter = 256`) + FNV-1a checksum
  - `05_quicksort` — Iterative Hoare quicksort + insertion cutoff (`2,000,000` `u64`s)
  - `06_sha256` — Pure-language streaming SHA-256 over `128 MiB`
  - `07_hashmap` — Open-addressing linear-probing hash table churn (`1.5M` insert, `500k` delete, `500k` insert, `2M` lookup)
  - `08_binary_trees` — Heap-allocated binary tree churn (`depth 4..16`; GC in H/D/V vs `malloc`/`free` in C)
  - `09_json_parse` — Recursive-descent JSON parser over `100,000` synthetic records (`~15 MiB`)
  - `10_dijkstra` — Sparse directed graph shortest paths (`200,000` nodes, `1,200,000` edges, 3 sources, binary min-heap)
- Cross-language harness [`scripts/run.py`](scripts/run.py) supporting parity-only checks, configurable warmup/run counts, median/min/max reporting, and JSON output.
- MIT license ([LICENSE](LICENSE)) and static project overview ([README.md](README.md)).

### Baseline Sample Run (Linux x86_64)

Recorded with `python3 scripts/run.py --warmup 1 --runs 5` (`5` timed runs after `1` warmup; values are medians in milliseconds). Compilers: `gcc 16.2.1` (`-O3 -std=c11 -lm`), `ldc2 1.43.0` (`-O3 -release -boundscheck=off`), `V 0.5.3` (`-prod`), `hlc 0.3.0` (`-O3`).

| Benchmark | C (`gcc`) | D (`ldc2`) | V (`v -prod`) | H (`hlc`) | Parity Checksum |
| :--- | ---: | ---: | ---: | ---: | :--- |
| `01_sieve` | 69.63 ms | 68.43 ms | 70.42 ms | 70.73 ms | `RESULT=5761455:17422162` |
| `02_nbody` | 749.75 ms | 751.03 ms | 1857.48 ms | 746.12 ms | `RESULT=-169031665` |
| `03_matmul` | 17.90 ms | 19.52 ms | 18.91 ms | 18.83 ms | `RESULT=26242188:15750000` |
| `04_mandelbrot` | 772.20 ms | 824.42 ms | 772.98 ms | 824.38 ms | `RESULT=1594960:14681621457362101993` |
| `05_quicksort` | 92.24 ms | 92.37 ms | 93.03 ms | 91.71 ms | `RESULT=1:19606741146561:9231308693830019223:18446737634249660920` |
| `06_sha256` | 296.29 ms | 329.08 ms | 294.85 ms | 326.48 ms | `RESULT=52bc53846995fd9be5576e1806b9aa336ed6c8a7ca6dba6ee19ca791617d1a53` |
| `07_hashmap` | 149.98 ms | 146.33 ms | 152.12 ms | 148.08 ms | `RESULT=1500000:1500000:5625008250000` |
| `08_binary_trees` | 180.57 ms | 292.48 ms | 116.48 ms | 1529.09 ms | `RESULT=262143:14592688:131071` |
| `09_json_parse` | 11.59 ms | 10.89 ms | 11.93 ms | 11.65 ms | `RESULT=200000:3250000:4999950000:4999950000:66666` |
| `10_dijkstra` | 90.00 ms | 88.72 ms | 213.05 ms | 87.95 ms | `RESULT=1301433947 4191` |

*Notes:* In `08_binary_trees`, C uses manual `malloc`/`free` while H, D, and V rely on garbage collection; H's collector (`runtime/hl_gc.hln`) is the primary bottleneck on high-churn object graphs. Sample numbers reflect one machine and compiler snapshot and will vary by CPU and toolchain version.
