# hbench

[![License: BSD-3-Clause](https://img.shields.io/badge/License-BSD_3--Clause-blue.svg)](LICENSE)

Cross-language synthetic benchmark suite for comparing **H** (`.hln`) against **C**, **C3**, **Rust**, **D**, **V**, **Go**, and **C#** on identical algorithms, inputs, and deterministic outputs.

> [!NOTE]
> **Developer's Note:** AI was used throughout development of this project.

## Purpose

`hbench` is a collection of synthetic single-threaded microbenchmarks designed for compiler performance debugging, codegen inspection, runtime/GC profiling, and regression tracking. Every benchmark emits a deterministic `RESULT=...` checksum line that the harness verifies for exact equality across all languages before recording timings.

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
| `benchmarks/08_binary_trees` | Heap-allocated binary tree churn (`depth 4..16`) | Allocator and GC throughput (GC in H/D/V/Go/C# vs manual/RAII in C/C3/Rust) |
| `benchmarks/09_json_parse` | Recursive-descent JSON parser over synthetic records | Byte scanning, string/number parsing, recursion |
| `benchmarks/10_dijkstra` | Sparse directed graph shortest paths (`200k` nodes) | Binary min-heap, irregular graph traversal, dynamic buffers |
| `benchmarks/11_fft` | In-place radix-2 Cooley-Tukey 1D FFT (`N = 262,144`, `12` passes) | Complex `f64` butterfly loops, bit-reversal, `sin`/`cos` |
| `benchmarks/12_raytrace` | `512x512` 3D sphere + checkerboard plane ray tracer (4 bounces) | Value struct math, branching, ray/sphere intersections |
| `benchmarks/13_lz77` | Hash-table LZ77 compression + decompression over `16 MiB` | Byte matching, sliding-window copies, hash table updates |
| `benchmarks/14_blake3` | Pure-language streaming BLAKE3 Merkle-tree hashing over `128 MiB` | 32-bit ARX quarter-rounds, stack Merkle reduction |
| `benchmarks/15_regex_nfa` | 29-state Thompson NFA bytecode VM across `400,000` lines | Small state-set simulation, switch dispatch, byte scans |

## Install

### Homebrew (Linux & macOS)

Installs `hlbench`, `hlbench-gui`, and the benchmark suite data, and registers the desktop launcher (`.desktop` on Linux, `.app` bundle on macOS):

```sh
brew install --HEAD buntatoes/tap/hbench
```

### `hlpkg` package manager

Installs the `hlbench` CLI and built-in `hlbench gui` launcher into `~/.local/bin`:

```sh
hlpkg install buntatoes/hbench --name hlbench
```

### `curl` install script

Installs `hlbench`, `hlbench-gui`, and `benchmarks/` into `~/.local` (customizable via `PREFIX`) and registers `hlbench-gui` in the user's applications directory:

```sh
curl -fsSL https://raw.githubusercontent.com/buntatoes/hbench/main/scripts/install.sh | sh
```

### Build from source

```sh
make build
make test
make install
```

## Running

Prerequisites on `PATH` (for the full suite): `gcc` (or `clang`), `c3c`, `rustc`, `ldc2`, `v`, `go`, `dotnet`, `hlc`, and `python3`.

```sh
# Compile and verify exact RESULT= parity across all languages
python3 scripts/run.py --check-only

# Run warmup + 5 timed iterations and print median/min/max in ms
python3 scripts/run.py --warmup 1 --runs 5

# Run a subset of benchmarks or languages
python3 scripts/run.py --only 06_sha256 --only 14_blake3 --langs c,c3,rs,go,cs,h
```

## Fairness & Measurement Notes

- All eight languages implement the same algorithm, constants, PRNG (`SplitMix64`), and workload size for each benchmark.
- Default release optimization flags are used per toolchain:
  - **C:** `gcc -O3 -std=c11 -lm` (or `--cc clang`)
  - **C3:** `c3c compile -O3`
  - **Rust:** `rustc -C opt-level=3`
  - **D:** `ldc2 -O3 -release -boundscheck=off`
  - **V:** `v -prod`
  - **Go:** `go build`
  - **C#:** Roslyn `csc.dll -optimize+` executed via `dotnet`
  - **H:** `hlc -O3`
- Timings measure full process wall-clock duration, so **C# (.NET)** includes host startup and tiered JIT compilation on each invocation.
- In `08_binary_trees`, C and C3 manually allocate and free nodes (`malloc`/`free`) and Rust uses `Box<Node>`, whereas H, D, V, Go, and C# rely on garbage collection. Interpret `08_binary_trees` as a collector-vs-manual/RAII allocation workload rather than equivalent memory management.
- These are synthetic microbenchmarks intended to give a rough view of single-threaded performance and compiler behavior; real application results vary by workload, CPU, and toolchain version. Recorded sample tables and version history live in [CHANGELOG.md](CHANGELOG.md).

## License

BSD 3-Clause License (BSD-3-Clause) — see [LICENSE](LICENSE).
