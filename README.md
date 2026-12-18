# hbench

[![License: BSD-3-Clause](https://img.shields.io/badge/License-BSD_3--Clause-green.svg)](LICENSE)

Cross-language synthetic benchmark suite comparing **H** (`.hln`) against **C**, **Zig**, **Rust**, **D**, **V**, **Go**, **C#**, and **Alien** (`.aln`) on identical algorithms, inputs, and deterministic outputs.

## Purpose

`hbench` provides single-threaded (`01`–`15`) and multi-threaded (`16`–`20`) microbenchmarks for compiler codegen inspection, runtime and GC profiling, and regression tracking. Every workload prints a deterministic `RESULT=...` checksum line that the harness verifies for exact equality across all selected languages before recording timings.

The repository also includes the native `hlbench` CLI and `hlbench-gui` desktop Levenshtein distance explorer written in H.

## Benchmarks

| Directory | Workload | Primary Stress Area |
| :--- | :--- | :--- |
| `benchmarks/01_sieve` | Odd-only bit-packed Sieve of Eratosthenes | Bit manipulation, L1/L2 cache bandwidth, integer loops |
| `benchmarks/02_nbody` | 5-body gravitational N-body simulation | Tight `f64` arithmetic, `sqrt`, register allocation |
| `benchmarks/03_matmul` | Dense `512x512` `f64` matrix multiplication (`i-k-j`) | Nested loop codegen, floating-point FMA/vectorization |
| `benchmarks/04_mandelbrot` | `2048x2048` Mandelbrot fractal + FNV-1a checksum | Branch-heavy inner `f64` loops, bit packing |
| `benchmarks/05_quicksort` | Iterative Hoare quicksort + insertion cutoff (`u64`) | Branch prediction, indirect swaps, partitioning |
| `benchmarks/06_sha256` | Pure-language streaming SHA-256 over `128 MiB` | 32-bit rotates, unrolled compression loops, endian loads |
| `benchmarks/07_hashmap` | Open-addressing linear-probing hash table churn | Random memory access, hashing, probing, tombstones |
| `benchmarks/08_binary_trees` | Heap-allocated binary tree churn (`depth 4..16`) | Allocator and GC throughput (GC in H/Alien/D/V/Go/C# vs manual/RAII in C/Zig/Rust) |
| `benchmarks/09_json_parse` | Recursive-descent JSON parser over synthetic records | Byte scanning, string/number parsing, recursion |
| `benchmarks/10_dijkstra` | Sparse directed graph shortest paths (`200k` nodes) | Binary min-heap, irregular graph traversal, dynamic buffers |
| `benchmarks/11_fft` | In-place radix-2 Cooley-Tukey 1D FFT (`N = 262,144`, `12` passes) | Complex `f64` butterfly loops, bit-reversal, `sin`/`cos` |
| `benchmarks/12_raytrace` | `512x512` 3D sphere + checkerboard plane ray tracer (4 bounces) | Value struct math, branching, ray/sphere intersections |
| `benchmarks/13_lz77` | Hash-table LZ77 compression + decompression over `16 MiB` | Byte matching, sliding-window copies, hash table updates |
| `benchmarks/14_blake3` | Pure-language streaming BLAKE3 Merkle-tree hashing over `128 MiB` | 32-bit ARX quarter-rounds, stack Merkle reduction |
| `benchmarks/15_regex_nfa` | 29-state Thompson NFA bytecode VM across `400,000` lines | Small state-set simulation, switch dispatch, byte scans |
| `benchmarks/16_mt_mandelbrot` | Multi-threaded `4096x4096` Mandelbrot fractal (16 workers) | Parallel `f64` loops, bit packing, worker scaling |
| `benchmarks/17_mt_matmul` | Multi-threaded `1024x1024` `f64` matrix multiply (16 workers) | Parallel row-strip compute, memory bandwidth |
| `benchmarks/18_mt_raytrace` | Multi-threaded `1024x1024` `4x4` SSAA ray tracer (16 workers) | Parallel FP math, branching, ray intersections |
| `benchmarks/19_mt_blake3` | Multi-threaded BLAKE3 over `256 MiB` (64 tasks, 16 workers) | Parallel ARX hashing, Merkle tree reduction |
| `benchmarks/20_mt_binary_trees` | Multi-threaded binary tree churn (`depth 4..16`, 16 workers) | Multi-threaded allocator and GC throughput |

## Install

### Homebrew (Linux & macOS)

Installs `hlbench`, `hlbench-gui`, and benchmark suite data, and registers the desktop launcher (`.desktop` on Linux, `.app` bundle on macOS):

```sh
brew install hlangdev/hlang/hbench
```

### `hlpkg` package manager

Installs `hlbench` (including `hlbench gui`) into `~/.local/bin`:

```sh
hlpkg install hlangdev/hbench --name hlbench
```

### Install script

Installs `hlbench`, `hlbench-gui`, and `benchmarks/` into `~/.local` (customizable via `PREFIX`) and registers `hlbench-gui` in the user's applications directory:

```sh
curl -fsSL https://raw.githubusercontent.com/hlangdev/hbench/main/scripts/install.sh | sh
```

### Build from source

```sh
make build
make test
make install
```

## Running

Prerequisites on `PATH` (for the full suite): `gcc` (or `clang`), `zig`, `rustc`, `ldc2`, `v`, `go`, `dotnet`, `hlc`, `alien`, and `python3`.

```sh
# Compile and verify exact RESULT= parity across all languages
python3 scripts/run.py --check-only

# Run warmup + 5 timed cold-process iterations and print median/min/max in ms
python3 scripts/run.py --warmup 1 --runs 5

# Run in-process steady-state iterations (C, H, and Alien)
python3 scripts/run.py --steady --langs c,h,aln --warmup 2 --runs 10

# Run a subset of benchmarks or languages
python3 scripts/run.py --only 06_sha256 --only 14_blake3 --langs c,zig,rs,go,cs,h,aln
```

## Fairness & Measurement Notes

- All nine languages implement the same algorithm, constants, PRNG (`SplitMix64`), and workload size for each benchmark.
- Default release optimization flags per toolchain:
  - **C:** `gcc -O3 -std=c11 -pthread -lm` (or `--cc clang`)
  - **Zig:** `zig build-exe -O ReleaseFast`
  - **Rust:** `rustc -C opt-level=3`
  - **D:** `ldc2 -O3 -release -boundscheck=off`
  - **V:** `v -prod`
  - **Go:** `go build`
  - **C#:** Roslyn `csc.dll -optimize+` executed via `dotnet`
  - **H:** `hlc -O3`
  - **Alien:** `alien --file bench.aln -O2 --out-elf <out>` (zero-libc native ELF64; emits AVX2/FMA3 by default on x86-64)
- Default timings measure full process wall-clock duration, so **C# (.NET)** includes host startup and tiered JIT compilation on each invocation. `--steady` runs in-process warmup and timed iterations using `CLOCK_MONOTONIC` (currently supported for C, H, and Alien).
- In `08_binary_trees` and `20_mt_binary_trees`, C and Zig manually allocate and free nodes and Rust uses `Box<Node>`, whereas H, Alien, D, V, Go, and C# rely on garbage collection. Interpret those two workloads as collector-vs-manual/RAII allocation benchmarks rather than identical memory management.
- These are synthetic microbenchmarks intended to inspect single-threaded and multi-threaded compiler and runtime behavior; real application performance varies by workload, hardware, and toolchain version. Recorded sample tables and version history live in [CHANGELOG.md](CHANGELOG.md).

## License

BSD 3-Clause License (BSD-3-Clause) — see [LICENSE](LICENSE).
