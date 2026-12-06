# hbench

Cross-language benchmark suite for comparing **H** (`.hln`) against **C**, **D**, and **V** on identical algorithms, inputs, and deterministic outputs.

## Purpose

`hbench` is designed for compiler performance debugging, codegen inspection, runtime/GC profiling, and regression tracking. Every benchmark emits a deterministic `RESULT=...` checksum line that the harness verifies for exact equality across all languages before recording timings.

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
| `benchmarks/08_binary_trees` | Heap-allocated binary tree churn (`depth 4..16`) | Allocator and GC throughput (GC in H/D/V vs `malloc`/`free` in C) |
| `benchmarks/09_json_parse` | Recursive-descent JSON parser over synthetic records | Byte scanning, string/number parsing, recursion |
| `benchmarks/10_dijkstra` | Sparse directed graph shortest paths (`200k` nodes) | Binary min-heap, irregular graph traversal, dynamic buffers |

## Running

Prerequisites on `PATH`: `gcc` (or `clang`), `ldc2`, `v`, `hlc`, and `python3`.

```sh
# Compile and verify exact RESULT= parity across all languages
python3 scripts/run.py --check-only

# Run warmup + 5 timed iterations and print median/min/max in ms
python3 scripts/run.py --warmup 1 --runs 5

# Run a subset of benchmarks or languages
python3 scripts/run.py --only 06_sha256 --only 10_dijkstra --langs c,d,v,h
```

## Fairness & Measurement Notes

- All four languages implement the same algorithm, constants, PRNG (`SplitMix64`), and workload size for each benchmark.
- Default release optimization flags are used per toolchain:
  - **C:** `gcc -O3 -std=c11 -lm` (or `--cc clang`)
  - **D:** `ldc2 -O3 -release -boundscheck=off`
  - **V:** `v -prod`
  - **H:** `hlc -O3`
- In `08_binary_trees`, C explicitly allocates and frees nodes with `malloc`/`free`, whereas H, D, and V allocate heap objects managed by their respective garbage collectors. Interpret `08_binary_trees` as a collector-vs-manual allocation workload rather than equivalent memory management.
- Benchmark runs are sensitive to CPU frequency scaling, thermal throttling, compiler version, and allocator/GC tuning. Recorded sample tables and version history live in [CHANGELOG.md](CHANGELOG.md).

## License

MIT — see [LICENSE](LICENSE).
