# Changelog

All notable changes and recorded benchmark samples for `hbench` are documented in this file.

## [Unreleased]

### Changed
- Changed project license from MIT to MIT-CMU ([LICENSE](LICENSE)).

### Added
- Compile-time scaling benchmark harness (`scripts/bench_compile.py`) comparing **C (`gcc`/`clang`)**, **V (`v`)**, **Go (`go`)**, **Rust (`rustc`)**, and **H (`hlc`)** across both existing `hbench` kernels and generated multi-thousand-line workloads (`200` to `20,000` LOC) with mandatory `RESULT=` parity verification.
- 5 new cross-language benchmarks (`benchmarks/11_fft` through `benchmarks/15_regex_nfa`) with deterministic `RESULT=` parity verification:
  - `11_fft` — In-place radix-2 Cooley-Tukey 1D FFT (`N = 262,144`, `12` passes)
  - `12_raytrace` — 3D sphere + checkerboard plane ray tracer (`512x512`, shadow rays, up to 4 reflection bounces)
  - `13_lz77` — Hash-table LZ77 compression + full round-trip decompression and FNV-1a verification over a `16 MiB` deterministic corpus
  - `14_blake3` — Pure-language streaming BLAKE3 Merkle-tree hashing over `128 MiB` (`128 x 1 MiB`)
  - `15_regex_nfa` — Thompson NFA bytecode VM (`.*(err|warn)[0-9]+:[a-z]+(dx|vk)[0-9a-f]+`) across `400,000` synthetic lines
- **C3** (`c3c`), **Rust** (`rustc`), **Go** (`go`), and **C#** (`.NET`) implementations (`bench.c3`, `bench.rs`, `bench.go`, `bench.cs`) across all 15 benchmarks (`01_sieve` through `15_regex_nfa`) and harness support in `scripts/run.py`.

### Sample Run (Linux x86_64, 15 benchmarks × 8 languages, 3 passes)

Recorded across 3 independent passes of `python3 scripts/run.py --langs c,c3,rs,d,v,go,cs,h --warmup 1 --runs 5` (`15` timed samples per language per benchmark; values are combined 15-sample medians in milliseconds). Compilers: `gcc 16.2.1` (`-O3 -std=c11 -lm`), `c3c 0.8.6` (`compile -O3`), `rustc 1.100.1` (`-C opt-level=3`), `ldc2 1.43.0` (`-O3 -release -boundscheck=off`), `V 0.5.3` (`-prod`), `go 1.27.4` (`go build`), `.NET 10.0.114` (`csc.dll -optimize+`), `hlc 0.3.2` (`-O3`).

| Benchmark | C (`gcc`) | C3 (`c3c`) | Rust (`rustc`) | D (`ldc2`) | V (`v -prod`) | Go (`go`) | C# (`.NET`) | H (`hlc`) | Parity Checksum |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| `01_sieve` | 70.22 ms | 77.48 ms | 67.15 ms | 69.45 ms | 71.32 ms | 112.26 ms | 123.01 ms | 69.86 ms | `RESULT=5761455:17422162` |
| `02_nbody` | 750.25 ms | 755.87 ms | 880.31 ms | 758.19 ms | 1854.77 ms | 1926.29 ms | 1039.58 ms | 756.22 ms | `RESULT=-169031665` |
| `03_matmul` | 17.49 ms | 19.63 ms | 18.42 ms | 19.28 ms | 18.75 ms | 56.25 ms | 58.14 ms | 18.89 ms | `RESULT=26242188:15750000` |
| `04_mandelbrot` | 772.47 ms | 821.22 ms | 821.70 ms | 824.16 ms | 773.90 ms | 777.76 ms | 842.44 ms | 824.07 ms | `RESULT=1594960:14681621457362101993` |
| `05_quicksort` | 93.09 ms | 92.53 ms | 95.66 ms | 93.08 ms | 94.13 ms | 96.75 ms | 151.14 ms | 91.47 ms | `RESULT=1:19606741146561:9231308693830019223:18446737634249660920` |
| `06_sha256` | 297.03 ms | 630.17 ms | 315.89 ms | 329.88 ms | 297.57 ms | 332.29 ms | 399.46 ms | 326.57 ms | `RESULT=52bc53846995fd9be5576e1806b9aa336ed6c8a7ca6dba6ee19ca791617d1a53` |
| `07_hashmap` | 148.71 ms | 149.11 ms | 160.04 ms | 150.12 ms | 153.16 ms | 175.71 ms | 188.73 ms | 150.26 ms | `RESULT=1500000:1500000:5625008250000` |
| `08_binary_trees` | 181.67 ms | 257.12 ms | 260.21 ms | 303.90 ms | 117.95 ms | 209.07 ms | 172.37 ms | 164.23 ms | `RESULT=262143:14592688:131071` |
| `09_json_parse` | 11.60 ms | 11.31 ms | 11.58 ms | 11.48 ms | 12.25 ms | 14.29 ms | 107.19 ms | 11.94 ms | `RESULT=200000:3250000:4999950000:4999950000:66666` |
| `10_dijkstra` | 88.85 ms | 75.09 ms | 89.35 ms | 89.92 ms | 215.72 ms | 108.18 ms | 143.94 ms | 90.08 ms | `RESULT=1301433947 4191` |
| `11_fft` | 80.79 ms | 71.26 ms | 71.73 ms | 71.47 ms | 91.00 ms | 78.97 ms | 95.29 ms | 72.07 ms | `RESULT=3998720:789757` |
| `12_raytrace` | 16.46 ms | 21.72 ms | 15.56 ms | 20.45 ms | 22.79 ms | 20.21 ms | 202.88 ms | 24.47 ms | `RESULT=9817260:12124669:15460613` |
| `13_lz77` | 45.42 ms | 56.43 ms | 43.58 ms | 42.51 ms | 58.76 ms | 56.09 ms | 90.15 ms | 43.80 ms | `RESULT=1843973:6235489784869813101` |
| `14_blake3` | 132.78 ms | 245.10 ms | 154.92 ms | 146.03 ms | 132.71 ms | 381.84 ms | 1280.71 ms | 142.05 ms | `RESULT=4ec337e3aad2c0aaa15e0b62f2e7d10c41aba0c3a4fa48f439e41c686e797ca7` |
| `15_regex_nfa` | 378.80 ms | 279.16 ms | 375.00 ms | 249.99 ms | 380.17 ms | 432.81 ms | 431.65 ms | 340.31 ms | `RESULT=99806:12534607399846086761` |

### Compile-Time Scaling Sample Run (Linux x86_64, 3 Ascending Sweeps)

Recorded across 3 ascending sweeps of `python3 scripts/bench_compile.py --langs c,clang,v,go,rs,h,h_c --mode both --suite scale --scales 10,50,125,250,500,1000 --warmup 1 --runs 1` (each unit emits 1 distinct 3-field `u64` struct, 1 branching bitwise loop function, and 1 dispatch call in `main`, seeded from runtime `argc`/`os.Args`/`hl_argc()` so `-O3` cannot constant-fold the call chain; exact `RESULT=` parity verified on every scale and sweep). Compilers: `gcc 16.2.1`, `clang 23.1.5`, `V 0.5.3` (`-nocache`), `go 1.27.4` (pre-warmed stdlib `GOCACHE`), `rustc 1.100.1`, `hlc 0.3.3` (LLVM and `--backend c`).

**Debug (`gcc -O0`, `clang -O0`, `v -nocache`, `go build -gcflags=all=-N -l`, `rustc -C opt-level=0`, `hlc -O0`, `hlc --backend c -O0`):**

| Scale | Units | C (`gcc`) | C (`clang`) | V (`v`) | Go (`go`) | Rust (`rustc`) | H (`hlc`) | H (`--backend c`) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `200 LOC` | 10 | 35.4 ms | 43.2 ms | 301.2 ms | 131.1 ms | 56.9 ms | 28.0 ms | 54.9 ms |
| `1k LOC` | 50 | 53.6 ms | 48.7 ms | 321.9 ms | 137.2 ms | 74.5 ms | 34.9 ms | 93.4 ms |
| `2.5k LOC` | 125 | 94.2 ms | 60.1 ms | 358.4 ms | 151.0 ms | 108.4 ms | 48.7 ms | 164.7 ms |
| `5k LOC` | 250 | 152.9 ms | 76.3 ms | 435.2 ms | 168.8 ms | 162.0 ms | 73.3 ms | 288.8 ms |
| `10k LOC` | 500 | 275.7 ms | 113.1 ms | 578.6 ms | 210.0 ms | 277.3 ms | 129.7 ms | 548.7 ms |
| `20k LOC` | 1000 | 529.1 ms | 187.1 ms | 888.6 ms | 289.6 ms | 507.2 ms | 254.7 ms | 1075.3 ms |

**Release (`gcc -O3`, `clang -O3`, `v -nocache -prod`, `go build`, `rustc -C opt-level=3`, `hlc -O3`, `hlc --backend c -O3`):**

| Scale | Units | C (`gcc`) | C (`clang`) | V (`v`) | Go (`go`) | Rust (`rustc`) | H (`hlc`) | H (`--backend c`) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `200 LOC` | 10 | 62.5 ms | 63.0 ms | 965.7 ms | 136.9 ms | 90.5 ms | 47.6 ms | 79.6 ms |
| `1k LOC` | 50 | 175.1 ms | 131.7 ms | 1109.2 ms | 147.6 ms | 188.1 ms | 127.1 ms | 198.6 ms |
| `2.5k LOC` | 125 | 402.0 ms | 284.7 ms | 1421.2 ms | 176.3 ms | 414.4 ms | 259.3 ms | 432.6 ms |
| `5k LOC` | 250 | 907.6 ms | 588.9 ms | 1991.4 ms | 221.8 ms | 876.5 ms | 553.0 ms | 956.8 ms |
| `10k LOC` | 500 | 1833.7 ms | 1406.0 ms | 3115.1 ms | 342.7 ms | 2366.5 ms | 1356.3 ms | 1927.2 ms |
| `20k LOC` | 1000 | 3911.4 ms | 4098.6 ms | 5726.6 ms | 302.3 ms | 8070.3 ms | 4088.1 ms | 4105.1 ms |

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
