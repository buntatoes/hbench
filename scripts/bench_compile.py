#!/usr/bin/env python3
"""Fair compile-time benchmark harness for hbench comparing H, C, V, Go, and Rust.

Measures both:
  1. Real-algorithm workloads from benchmarks/ (existing suite)
  2. Scalable synthetic programs (1k / 5k / 10k LOC of structs, loops, branches,
     and dispatch) with exact RESULT= parity verification across all languages.

Supports both debug (-O0 / v / go) and release (-O3 / v -prod / go) profiles.
"""

import argparse
import json
import os
import platform
import shutil
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BENCH_DIR = ROOT / "benchmarks"
BUILD_DIR = ROOT / "build" / "compile_bench"


def detect_version(cmd: list[str]) -> str:
    try:
        out = subprocess.check_output(cmd, stderr=subprocess.STDOUT, text=True, timeout=10)
        return out.strip().splitlines()[0]
    except Exception:
        return "unavailable"


def get_compile_specs(cc: str) -> dict[str, dict]:
    return {
        "c": {
            "label": f"C ({cc})",
            "ext": "c",
            "tool": cc,
            "version_cmd": [cc, "--version"],
            "debug": lambda src, out: [cc, "-O0", "-std=c11", str(src), "-lm", "-o", str(out)],
            "release": lambda src, out: [cc, "-O3", "-std=c11", str(src), "-lm", "-o", str(out)],
        },
        "clang": {
            "label": "C (clang)",
            "ext": "c",
            "tool": "clang",
            "version_cmd": ["clang", "--version"],
            "debug": lambda src, out: ["clang", "-O0", "-std=c11", str(src), "-lm", "-o", str(out)],
            "release": lambda src, out: ["clang", "-O3", "-std=c11", str(src), "-lm", "-o", str(out)],
        },
        "v": {
            "label": "V (v)",
            "ext": "v",
            "tool": "v",
            "version_cmd": ["v", "version"],
            "debug": lambda src, out: ["v", "-nocache", str(src), "-o", str(out)],
            "release": lambda src, out: ["v", "-nocache", "-prod", str(src), "-o", str(out)],
        },
        "go": {
            "label": "Go (go)",
            "ext": "go",
            "tool": "go",
            "version_cmd": ["go", "version"],
            "debug": lambda src, out: ["go", "build", "-gcflags=all=-N -l", "-o", str(out), str(src)],
            "release": lambda src, out: ["go", "build", "-o", str(out), str(src)],
        },
        "rs": {
            "label": "Rust (rustc)",
            "ext": "rs",
            "tool": "rustc",
            "version_cmd": ["rustc", "--version"],
            "debug": lambda src, out: ["rustc", "-C", "opt-level=0", str(src), "-o", str(out)],
            "release": lambda src, out: ["rustc", "-C", "opt-level=3", str(src), "-o", str(out)],
        },
        "h": {
            "label": "H (hlc)",
            "ext": "hln",
            "tool": "hlc",
            "version_cmd": ["hlc", "--version"],
            "debug": lambda src, out: ["hlc", "-O0", str(src), "-o", str(out)],
            "release": lambda src, out: ["hlc", "-O3", str(src), "-o", str(out)],
        },
        "h_c": {
            "label": "H (hlc --backend c)",
            "ext": "hln",
            "tool": "hlc",
            "version_cmd": ["hlc", "--version"],
            "debug": lambda src, out: ["hlc", "--backend", "c", "-O0", str(src), "-o", str(out)],
            "release": lambda src, out: ["hlc", "--backend", "c", "-O3", str(src), "-o", str(out)],
        },
    }


# ---------------------------------------------------------------------------
# Scalable identical source generator (exact RESULT= parity across C, V, Go, Rust, H)
# Each unit emits 1 distinct struct (~5 lines) + 1 non-trivial function (~14 lines)
# + 1 dispatch call in main (~1 line) = ~20 LOC per unit.
# ---------------------------------------------------------------------------

def gen_c_scale(units: int) -> str:
    parts = [
        "#include <stdint.h>",
        "#include <stdio.h>",
        "",
    ]
    for i in range(units):
        c1 = (i * 2654435761 + 17) & 0xFFFFFFFF
        c2 = (i * 2246822519 + 31) & 0xFFFFFFFF
        parts.append(
            f"typedef struct {{ uint64_t a; uint64_t b; uint64_t c; }} Node{i};\n"
            f"static uint64_t eval_{i}(uint64_t x) {{\n"
            f"  Node{i} n = {{ x ^ {c1}ULL, x + {c2}ULL, (x >> 3) ^ {i + 7}ULL }};\n"
            f"  uint64_t acc = n.a;\n"
            f"  for (int k = 0; k < 4; k++) {{\n"
            f"    if ((acc & 1ULL) != 0ULL) {{\n"
            f"      acc = (acc ^ n.b) + (uint64_t)(k + {i & 15});\n"
            f"    }} else {{\n"
            f"      acc = (acc + n.c) ^ ((uint64_t)k * 131ULL);\n"
            f"    }}\n"
            f"    acc = (acc << 7) | (acc >> 57);\n"
            f"  }}\n"
            f"  return acc ^ n.b;\n"
            f"}}\n"
        )
    parts.append(
        "int main(int argc, char **argv) {\n"
        "  (void)argv;\n"
        "  uint64_t h = 0x9E3779B97F4A7C15ULL;\n"
        "  if (argc > 999999) h += 1ULL;"
    )
    for i in range(units):
        parts.append(f"  h ^= eval_{i}(h + {i}ULL);")
    parts.append('  printf("RESULT=%016llx\\n", (unsigned long long)h);\n  return 0;\n}\n')
    return "\n".join(parts)


def gen_h_scale(units: int) -> str:
    parts = []
    for i in range(units):
        c1 = (i * 2654435761 + 17) & 0xFFFFFFFF
        c2 = (i * 2246822519 + 31) & 0xFFFFFFFF
        parts.append(
            f"struct Node{i}\n"
            f"  a: U64\n"
            f"  b: U64\n"
            f"  c: U64\n"
            f"end\n"
            f"def eval_{i}(x: U64) -> U64\n"
            f"  n = Node{i}.new(x ^ {c1}.to_u64, x + {c2}.to_u64, (x >> 3) ^ {i + 7}.to_u64)\n"
            f"  acc = n.a\n"
            f"  k: U64 = 0\n"
            f"  while k < 4\n"
            f"    if (acc & 1) != 0\n"
            f"      acc = (acc ^ n.b) + (k + {i & 15}.to_u64)\n"
            f"    else\n"
            f"      acc = (acc + n.c) ^ (k * 131)\n"
            f"    end\n"
            f"    acc = (acc << 7) | (acc >> 57)\n"
            f"    k += 1\n"
            f"  end\n"
            f"  acc ^ n.b\n"
            f"end\n"
        )
    parts.append(
        'extern "C" def printf(fmt: Ptr[U8], v: U64) -> I32 = "printf"\n'
        'extern "C" def hl_argc() -> I32 = "hl_argc"\n'
        "def main() -> I32\n"
        "  h: U64 = 0x9E3779B97F4A7C15\n"
        "  if hl_argc() > 999999\n"
        "    h = h + 1\n"
        "  end\n"
    )
    for i in range(units):
        parts.append(f"  h = h ^ eval_{i}(h + {i}.to_u64)")
    parts.append('  _ = printf("RESULT=%016llx\\n", h)\n  0\nend\n')
    return "\n".join(parts)


def gen_v_scale(units: int) -> str:
    parts = ["module main\nimport os\n"]
    for i in range(units):
        c1 = (i * 2654435761 + 17) & 0xFFFFFFFF
        c2 = (i * 2246822519 + 31) & 0xFFFFFFFF
        parts.append(
            f"struct Node{i} {{\n"
            f"  a u64\n"
            f"  b u64\n"
            f"  c u64\n"
            f"}}\n"
            f"fn eval_{i}(x u64) u64 {{\n"
            f"  n := Node{i}{{ a: x ^ u64({c1}), b: x + u64({c2}), c: (x >> 3) ^ u64({i + 7}) }}\n"
            f"  mut acc := n.a\n"
            f"  for k := u64(0); k < 4; k++ {{\n"
            f"    if (acc & 1) != 0 {{\n"
            f"      acc = (acc ^ n.b) + (k + u64({i & 15}))\n"
            f"    }} else {{\n"
            f"      acc = (acc + n.c) ^ (k * 131)\n"
            f"    }}\n"
            f"    acc = (acc << 7) | (acc >> 57)\n"
            f"  }}\n"
            f"  return acc ^ n.b\n"
            f"}}\n"
        )
    parts.append("fn main() {\n  mut h := u64(0x9E3779B97F4A7C15)\n  if os.args.len > 999999 { h += 1 }")
    for i in range(units):
        parts.append(f"  h ^= eval_{i}(h + u64({i}))")
    parts.append("  println('RESULT=${h:016x}')\n}\n")
    return "\n".join(parts)


def gen_go_scale(units: int) -> str:
    parts = ['package main\n\nimport (\n\t"fmt"\n\t"os"\n)\n']
    for i in range(units):
        c1 = (i * 2654435761 + 17) & 0xFFFFFFFF
        c2 = (i * 2246822519 + 31) & 0xFFFFFFFF
        parts.append(
            f"type Node{i} struct {{\n"
            f"  a uint64\n"
            f"  b uint64\n"
            f"  c uint64\n"
            f"}}\n"
            f"func eval_{i}(x uint64) uint64 {{\n"
            f"  n := Node{i}{{a: x ^ {c1}, b: x + {c2}, c: (x >> 3) ^ {i + 7}}}\n"
            f"  acc := n.a\n"
            f"  for k := uint64(0); k < 4; k++ {{\n"
            f"    if (acc & 1) != 0 {{\n"
            f"      acc = (acc ^ n.b) + (k + {i & 15})\n"
            f"    }} else {{\n"
            f"      acc = (acc + n.c) ^ (k * 131)\n"
            f"    }}\n"
            f"    acc = (acc << 7) | (acc >> 57)\n"
            f"  }}\n"
            f"  return acc ^ n.b\n"
            f"}}\n"
        )
    parts.append("func main() {\n  var h uint64 = 0x9E3779B97F4A7C15\n  if len(os.Args) > 999999 { h += 1 }")
    for i in range(units):
        parts.append(f"  h ^= eval_{i}(h + {i})")
    parts.append('  fmt.Printf("RESULT=%016x\\n", h)\n}\n')
    return "\n".join(parts)


def gen_rs_scale(units: int) -> str:
    parts = []
    for i in range(units):
        c1 = (i * 2654435761 + 17) & 0xFFFFFFFF
        c2 = (i * 2246822519 + 31) & 0xFFFFFFFF
        parts.append(
            f"struct Node{i} {{ a: u64, b: u64, c: u64 }}\n"
            f"fn eval_{i}(x: u64) -> u64 {{\n"
            f"  let n = Node{i} {{ a: x ^ {c1}u64, b: x.wrapping_add({c2}u64), c: (x >> 3) ^ {i + 7}u64 }};\n"
            f"  let mut acc = n.a;\n"
            f"  for k in 0u64..4u64 {{\n"
            f"    if (acc & 1) != 0 {{\n"
            f"      acc = (acc ^ n.b).wrapping_add(k + {i & 15}u64);\n"
            f"    }} else {{\n"
            f"      acc = acc.wrapping_add(n.c) ^ k.wrapping_mul(131);\n"
            f"    }}\n"
            f"    acc = acc.rotate_left(7);\n"
            f"  }}\n"
            f"  acc ^ n.b\n"
            f"}}\n"
        )
    parts.append("fn main() {\n  let mut h: u64 = 0x9E3779B97F4A7C15;\n  if std::env::args().len() > 999999 { h = h.wrapping_add(1); }")
    for i in range(units):
        parts.append(f"  h ^= eval_{i}(h.wrapping_add({i}u64));")
    parts.append('  println!("RESULT={:016x}", h);\n}\n')
    return "\n".join(parts)


GENERATORS = {
    "c": gen_c_scale,
    "clang": gen_c_scale,
    "h": gen_h_scale,
    "h_c": gen_h_scale,
    "v": gen_v_scale,
    "go": gen_go_scale,
    "rs": gen_rs_scale,
}


def warm_go_stdlib(gocache: Path, base_env: dict[str, str]) -> None:
    """Warm Go stdlib package cache (fmt/runtime) so Go is compared fairly against
    precompiled libc / libstd.rlib / libhl_rt, without caching the benchmark file itself."""
    env = base_env.copy()
    env["GO111MODULE"] = "off"
    env["GOCACHE"] = str(gocache)
    with tempfile.TemporaryDirectory(prefix="hbench_gowarm_") as td:
        src = Path(td) / "warm.go"
        out = Path(td) / "warm"
        src.write_text('package main\nimport ("fmt"; "os")\nfunc main() { fmt.Println(len(os.Args)) }\n', encoding="utf-8")
        subprocess.run(["go", "build", "-o", str(out), str(src)], env=env, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        subprocess.run(["go", "build", "-gcflags=all=-N -l", "-o", str(out), str(src)], env=env, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)


def measure_compile(
    lang: str,
    spec: dict,
    mode: str,
    src_path: Path,
    base_env: dict[str, str],
    gocache: Path,
    warmup: int,
    runs: int,
) -> tuple[float, float, float, str, list[float]]:
    """Measure clean compilation of src_path (excluding Go stdlib cold rebuild,
    preventing main-package cache hits via a unique per-run trailing comment)."""
    env = base_env.copy()
    if lang == "go":
        env["GO111MODULE"] = "off"
        env["GOCACHE"] = str(gocache)

    raw_src = src_path.read_text(encoding="utf-8")
    comment_pfx = "#" if lang in ("h", "h_c") else "//"
    samples: list[float] = []
    result_line = ""

    total_iters = warmup + runs
    with tempfile.TemporaryDirectory(prefix=f"hbench_c_{lang}_") as td:
        tdir = Path(td)
        for it in range(total_iters):
            iter_src = tdir / f"bench_{it}.{spec['ext']}"
            iter_out = tdir / f"bin_{it}"
            # Unique trailing comment forces Go/V/etc. to actually compile the source file
            iter_src.write_text(raw_src + f"\n{comment_pfx} hbench-compile-iter-{it}-{time.time_ns()}\n", encoding="utf-8")

            cmd = spec[mode](iter_src, iter_out)
            t0 = time.perf_counter()
            proc = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
            elapsed_ms = (time.perf_counter() - t0) * 1000.0
            if proc.returncode != 0:
                raise RuntimeError(
                    f"compile failed ({lang} {mode}): {' '.join(cmd)}\n{proc.stdout}\n{proc.stderr}"
                )

            if it == 0:
                run_p = subprocess.run([str(iter_out)], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, check=True)
                for ln in run_p.stdout.splitlines():
                    if ln.startswith("RESULT="):
                        result_line = ln.strip()
            if it >= warmup:
                samples.append(elapsed_ms)

    return statistics.median(samples), min(samples), max(samples), result_line, samples


def main() -> int:
    parser = argparse.ArgumentParser(description="Benchmark compile times across C, V, Go, Rust, and H.")
    parser.add_argument("--langs", default="c,clang,v,go,rs,h,h_c", help="Comma-separated languages (c,clang,v,go,rs,h,h_c)")
    parser.add_argument("--cc", default="gcc", help="C compiler for 'c' (default: gcc)")
    parser.add_argument("--mode", choices=["debug", "release", "both"], default="both", help="Compile profile")
    parser.add_argument("--suite", choices=["existing", "scale", "both"], default="both", help="Workload set")
    parser.add_argument("--scales", default="50,250,500", help="Unit counts for scale suite (~20 LOC/unit: 50=1k, 250=5k, 500=10k LOC)")
    parser.add_argument("--existing", default="06_sha256,09_json_parse,12_raytrace,15_regex_nfa", help="Existing hbench dirs to time")
    parser.add_argument("--warmup", type=int, default=1, help="Warmup compiles per case (default: 1)")
    parser.add_argument("--runs", type=int, default=3, help="Timed compiles per case (default: 3)")
    parser.add_argument("--json", dest="json_out", help="Optional JSON output path")
    args = parser.parse_args()

    specs = get_compile_specs(args.cc)
    langs = [x.strip().lower() for x in args.langs.split(",") if x.strip()]
    for lang in langs:
        if lang not in specs:
            print(f"error: unknown language '{lang}'", file=sys.stderr)
            return 2
        if shutil.which(specs[lang]["tool"]) is None:
            print(f"error: compiler '{specs[lang]['tool']}' not found in PATH", file=sys.stderr)
            return 2

    modes = ["debug", "release"] if args.mode == "both" else [args.mode]
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    base_env = os.environ.copy()
    base_env.setdefault("TMPDIR", "/tmp")

    gocache = BUILD_DIR / "gocache"
    if "go" in langs:
        gocache.mkdir(parents=True, exist_ok=True)
        warm_go_stdlib(gocache, base_env)

    versions = {lang: detect_version(specs[lang]["version_cmd"]) for lang in langs}
    print(f"Platform : {platform.system()} {platform.machine()}")
    for lang in langs:
        print(f"Compiler : {specs[lang]['label']} -> {versions[lang]}")
    print(f"Settings : modes={','.join(modes)}, warmup={args.warmup}, runs={args.runs}")
    print("Fairness : Go stdlib pre-warmed (matches precompiled libc/libstd/libhl_rt);")
    print("           unique per-iteration source token + V -nocache ensure full recompile each run.")
    print()

    # Build workload list: [(name, {lang: (src_path, loc_count)})]
    workloads: list[tuple[str, dict[str, tuple[Path, int]]]] = []

    if args.suite in ("existing", "both"):
        for bname in [x.strip() for x in args.existing.split(",") if x.strip()]:
            bdir = BENCH_DIR / bname
            if not bdir.is_dir():
                continue
            wmap = {}
            ok = True
            for lang in langs:
                src = bdir / f"bench.{specs[lang]['ext']}"
                if not src.exists():
                    ok = False
                    break
                loc = len(src.read_text(encoding="utf-8").splitlines())
                wmap[lang] = (src, loc)
            if ok:
                workloads.append((bname, wmap))

    scale_dir = BUILD_DIR / "generated"
    if args.suite in ("scale", "both"):
        scale_dir.mkdir(parents=True, exist_ok=True)
        for u_str in [x.strip() for x in args.scales.split(",") if x.strip()]:
            units = int(u_str)
            approx_k = max(1, round(units * 20 / 1000))
            wname = f"scale_{approx_k}k_loc ({units} units)"
            wmap = {}
            for lang in langs:
                code = GENERATORS[lang](units)
                p = scale_dir / f"scale_{units}_{lang}.{specs[lang]['ext']}"
                p.write_text(code, encoding="utf-8")
                wmap[lang] = (p, len(code.splitlines()))
            workloads.append((wname, wmap))

    report = {
        "platform": f"{platform.system()} {platform.machine()}",
        "compilers": versions,
        "warmup": args.warmup,
        "runs": args.runs,
        "results": {},
    }

    for mode in modes:
        print(f"\n================ COMPILE TIME: {mode.upper()} ================\n", flush=True)
        mode_rows: list[tuple[str, dict[str, tuple[float, int]]]] = []
        report["results"][mode] = {}

        for wname, wmap in workloads:
            print(f"=== {wname} [{mode}] ===", flush=True)
            parity: dict[str, str] = {}
            row: dict[str, tuple[float, int]] = {}
            report["results"][mode][wname] = {}
            for lang in langs:
                src, loc = wmap[lang]
                med, mn, mx, res, samples = measure_compile(
                    lang, specs[lang], mode, src, base_env, gocache, args.warmup, args.runs
                )
                parity[lang] = res
                row[lang] = (med, loc)
                loc_s = (loc / (med / 1000.0)) if med > 0 else 0.0
                report["results"][mode][wname][lang] = {
                    "loc": loc,
                    "median_ms": round(med, 2),
                    "min_ms": round(mn, 2),
                    "max_ms": round(mx, 2),
                    "loc_per_sec": round(loc_s, 1),
                    "result": res,
                }
                print(
                    f"  {lang:5s} ({loc:5d} LOC) : median={med:8.2f} ms  min={mn:8.2f} ms  ({loc_s:9.0f} LOC/s)",
                    flush=True,
                )
            unique = set(parity.values())
            if len(unique) != 1:
                print(f"  WARNING: parity mismatch: {parity}", file=sys.stderr)
            else:
                print(f"  parity             : OK ({next(iter(unique))})", flush=True)
            mode_rows.append((wname, row))

        print(f"\n### Summary — {mode.upper()} Compile Time (Median ms)\n")
        print("| Workload | " + " | ".join(specs[l]["label"] for l in langs) + " |")
        print("| :--- | " + " | ".join("---:" for _ in langs) + " |")
        for wname, row in mode_rows:
            cells = [f"{row[l][0]:.1f} ms" for l in langs]
            print(f"| `{wname}` | " + " | ".join(cells) + " |")

        print(f"\n### Summary — {mode.upper()} Throughput (LOC / sec)\n")
        print("| Workload | " + " | ".join(specs[l]["label"] for l in langs) + " |")
        print("| :--- | " + " | ".join("---:" for _ in langs) + " |")
        for wname, row in mode_rows:
            cells = [f"{int(row[l][1] / (row[l][0] / 1000.0)):,} LOC/s" for l in langs]
            print(f"| `{wname}` | " + " | ".join(cells) + " |")

    if args.json_out:
        Path(args.json_out).write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
