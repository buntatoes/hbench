#!/usr/bin/env python3
"""Compile, parity-check, and time the hbench suite across C, C3, Rust, D, V, Go, C#, H, and Alien."""

import argparse
import glob
import json
import os
import platform
import shutil
import statistics
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BENCH_DIR = ROOT / "benchmarks"
BUILD_DIR = ROOT / "build"


def detect_version(cmd: list[str]) -> str:
    try:
        out = subprocess.check_output(cmd, stderr=subprocess.STDOUT, text=True, timeout=10)
        first = out.strip().splitlines()[0].strip()
        if "Alien -- " in first:
            first = first[first.index("Alien -- ") :]
        return first
    except Exception:
        return "unavailable"


def find_dotnet_csc() -> tuple[str | None, list[str]]:
    dotnet_bin = shutil.which("dotnet")
    if not dotnet_bin:
        return None, []
    roots = [Path("/usr/share/dotnet"), Path("/usr/lib/dotnet"), Path(dotnet_bin).resolve().parent]
    for root in roots:
        cscs = sorted(glob.glob(str(root / "sdk" / "*" / "Roslyn" / "bincore" / "csc.dll")))
        refs = sorted(glob.glob(str(root / "packs" / "Microsoft.NETCore.App.Ref" / "*" / "ref" / "net*")))
        if cscs and refs:
            ref_dlls = sorted(glob.glob(str(Path(refs[-1]) / "*.dll")))
            return cscs[-1], ref_dlls
    return None, []


def get_lang_specs(cc: str) -> dict[str, dict]:
    csc_dll, cs_refs = find_dotnet_csc()
    cs_tfm = "net10.0"
    cs_fw_ver = "10.0.0"
    if cs_refs:
        tfm_dir = Path(cs_refs[0]).parent.name
        if tfm_dir.startswith("net"):
            cs_tfm = tfm_dir
            cs_fw_ver = tfm_dir[3:] + ".0"

    def build_cs(src: Path, out: Path) -> list[str]:
        if not csc_dll or not cs_refs:
            raise RuntimeError("dotnet Roslyn csc.dll or Microsoft.NETCore.App.Ref not found")
        dll_path = out.with_suffix(".dll")
        rc_path = out.with_suffix(".runtimeconfig.json")
        rc = {
            "runtimeOptions": {
                "tfm": cs_tfm,
                "framework": {
                    "name": "Microsoft.NETCore.App",
                    "version": cs_fw_ver,
                },
            }
        }
        rc_path.write_text(json.dumps(rc), encoding="utf-8")
        cmd = ["dotnet", csc_dll, "-nologo", "-optimize+", "-target:exe", f"-out:{dll_path}"]
        cmd.extend(f"-r:{r}" for r in cs_refs)
        cmd.append(str(src))
        return cmd

    return {
        "c": {
            "label": f"C ({cc})",
            "ext": "c",
            "tool": cc,
            "version_cmd": [cc, "--version"],
            "compile": lambda src, out: [cc, "-O3", "-std=c11", "-pthread", str(src), "-lm", "-o", str(out)],
            "run": lambda src, out: [str(out)],
        },
        "c3": {
            "label": "C3 (c3c)",
            "ext": "c3",
            "tool": "c3c",
            "version_cmd": ["c3c", "--version"],
            "compile": lambda src, out: ["c3c", "compile", "-O3", str(src), "-o", str(out)],
            "run": lambda src, out: [str(out)],
        },
        "rs": {
            "label": "Rust (rustc)",
            "ext": "rs",
            "tool": "rustc",
            "version_cmd": ["rustc", "--version"],
            "compile": lambda src, out: ["rustc", "-C", "opt-level=3", str(src), "-o", str(out)],
            "run": lambda src, out: [str(out)],
        },
        "d": {
            "label": "D (ldc2)",
            "ext": "d",
            "tool": "ldc2",
            "version_cmd": ["ldc2", "--version"],
            "compile": lambda src, out: [
                "ldc2",
                "-O3",
                "-release",
                "-boundscheck=off",
                str(src),
                f"-of={out}",
            ],
            "run": lambda src, out: [str(out)],
        },
        "v": {
            "label": "V (v -prod)",
            "ext": "v",
            "tool": "v",
            "version_cmd": ["v", "version"],
            "compile": lambda src, out: ["v", "-prod", str(src), "-o", str(out)],
            "run": lambda src, out: [str(out)],
        },
        "go": {
            "label": "Go (go)",
            "ext": "go",
            "tool": "go",
            "version_cmd": ["go", "version"],
            "compile": lambda src, out: ["go", "build", "-o", str(out), str(src)],
            "run": lambda src, out: [str(out)],
            "env": {"GO111MODULE": "off", "GOCACHE": "/tmp/hbench_gocache"},
        },
        "cs": {
            "label": "C# (.NET)",
            "ext": "cs",
            "tool": "dotnet",
            "version_cmd": ["dotnet", "--version"],
            "compile": build_cs,
            "run": lambda src, out: ["dotnet", str(out.with_suffix(".dll"))],
            "env": {"DOTNET_CLI_TELEMETRY_OPTOUT": "1", "DOTNET_SKIP_FIRST_TIME_EXPERIENCE": "1"},
        },
        "h": {
            "label": "H (hlc)",
            "ext": "hln",
            "tool": "hlc",
            "version_cmd": ["hlc", "--version"],
            "compile": lambda src, out: ["hlc", "-O3", str(src), "-o", str(out)],
            "run": lambda src, out: [str(out)],
        },
        "aln": {
            "label": "Alien (alien)",
            "ext": "aln",
            "tool": "alien",
            "version_cmd": ["alien", "--help"],
            "compile": lambda src, out: ["alien", "--file", str(src), "-O2", "--out-elf", str(out)],
            "run": lambda src, out: [str(out)],
        },
    }


def run_cmd(cmd: list[str], env: dict[str, str]) -> tuple[float, str]:
    t0 = time.perf_counter()
    proc = subprocess.run(
        cmd,
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        check=True,
    )
    elapsed_ms = (time.perf_counter() - t0) * 1000.0
    result_line = ""
    for line in proc.stdout.splitlines():
        if line.startswith("RESULT="):
            result_line = line.strip()
    if not result_line:
        raise RuntimeError(f"{cmd} did not emit a RESULT= line (stdout={proc.stdout!r})")
    return elapsed_ms, result_line


def discover_benchmarks(filters: list[str], suite: str = "all") -> list[Path]:
    dirs = sorted(p for p in BENCH_DIR.iterdir() if p.is_dir())
    if suite != "all":
        filtered = []
        for d in dirs:
            prefix = d.name.split("_", 1)[0]
            if not prefix.isdigit():
                continue
            num = int(prefix)
            if suite == "st" and 1 <= num <= 15:
                filtered.append(d)
            elif suite == "mt" and num >= 16:
                filtered.append(d)
        dirs = filtered
    if not filters:
        return dirs
    out = []
    for d in dirs:
        if any(f in d.name for f in filters):
            out.append(d)
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description="Run hbench cross-language benchmark suite.")
    parser.add_argument(
        "--langs",
        default="c,c3,rs,d,v,go,cs,h,aln",
        help="Comma-separated languages (c,c3,rs,d,v,go,cs,h,aln)",
    )
    parser.add_argument("--cc", default="gcc", help="C compiler binary (default: gcc)")
    parser.add_argument(
        "--suite",
        choices=["all", "st", "mt"],
        default="all",
        help="Benchmark suite to run: all, st (01..15), or mt (16..20)",
    )
    parser.add_argument("--only", action="append", default=[], help="Filter benchmark directory names")
    parser.add_argument("--warmup", type=int, default=1, help="Warmup runs per binary (default: 1)")
    parser.add_argument("--runs", type=int, default=5, help="Timed runs per binary (default: 5)")
    parser.add_argument("--check-only", action="store_true", help="Compile and parity-check only")
    parser.add_argument("--json", dest="json_out", help="Write raw JSON results to file")
    args = parser.parse_args()

    specs = get_lang_specs(args.cc)
    langs = [x.strip().lower() for x in args.langs.split(",") if x.strip()]
    for lang in langs:
        if lang not in specs:
            print(f"error: unknown language '{lang}'", file=sys.stderr)
            return 2
        if shutil.which(specs[lang]["tool"]) is None:
            print(f"error: compiler '{specs[lang]['tool']}' not found in PATH", file=sys.stderr)
            return 2

    benches = discover_benchmarks(args.only, args.suite)
    if not benches:
        print("error: no benchmarks matched", file=sys.stderr)
        return 2

    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    base_env = os.environ.copy()
    base_env.setdefault("TMPDIR", "/tmp")

    versions = {lang: detect_version(specs[lang]["version_cmd"]) for lang in langs}
    print(f"Platform : {platform.system()} {platform.machine()}")
    for lang in langs:
        print(f"Compiler : {specs[lang]['label']} -> {versions[lang]}")
    print(f"Settings : suite={args.suite}, warmup={args.warmup}, runs={args.runs}")
    print()

    summary = {
        "platform": f"{platform.system()} {platform.machine()}",
        "compilers": versions,
        "suite": args.suite,
        "warmup": args.warmup,
        "runs": args.runs,
        "benchmarks": {},
    }

    failures = 0
    for bdir in benches:
        bname = bdir.name
        print(f"=== {bname} ===", flush=True)
        run_cmds: dict[str, tuple[list[str], dict[str, str]]] = {}
        compile_ok = True
        for lang in langs:
            spec = specs[lang]
            src = bdir / f"bench.{spec['ext']}"
            if not src.exists():
                print(f"  [{lang}] MISSING {src.name}", file=sys.stderr)
                compile_ok = False
                failures += 1
                continue
            lang_env = base_env.copy()
            lang_env.update(spec.get("env", {}))
            out_bin = BUILD_DIR / f"{bname}_{lang}"
            if spec["compile"] is not None:
                cmd = spec["compile"](src, out_bin)
                proc = subprocess.run(cmd, env=lang_env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
                if proc.returncode != 0:
                    print(f"  [{lang}] COMPILE FAILED: {' '.join(cmd)}", file=sys.stderr)
                    if proc.stdout.strip():
                        print(proc.stdout.strip(), file=sys.stderr)
                    if proc.stderr.strip():
                        print(proc.stderr.strip(), file=sys.stderr)
                    compile_ok = False
                    failures += 1
                    continue
            run_cmds[lang] = (spec["run"](src, out_bin), lang_env)

        if not compile_ok:
            continue

        # Mandatory parity check before timing (counts as 1st warmup run)
        results_seen: dict[str, str] = {}
        first_timings: dict[str, float] = {}
        parity_ok = True
        for lang in langs:
            try:
                ms, res = run_cmd(*run_cmds[lang])
                results_seen[lang] = res
                first_timings[lang] = ms
            except Exception as exc:
                print(f"  [{lang}] RUN FAILED: {exc}", file=sys.stderr)
                parity_ok = False
                failures += 1

        if not parity_ok:
            continue

        unique = set(results_seen.values())
        if len(unique) != 1:
            print(f"  PARITY MISMATCH in {bname}:", file=sys.stderr)
            for lang, res in results_seen.items():
                print(f"    {lang}: {res}", file=sys.stderr)
            failures += 1
            continue

        canonical = next(iter(unique))
        print(f"  parity   : OK ({canonical})", flush=True)
        if args.check_only:
            continue

        b_entry = {"result": canonical, "timings_ms": {}}
        for lang in langs:
            for _ in range(max(0, args.warmup - 1)):
                run_cmd(*run_cmds[lang])
            samples = []
            for _ in range(args.runs):
                ms, res = run_cmd(*run_cmds[lang])
                if res != canonical:
                    print(f"  [{lang}] NONDETERMINISTIC RESULT: {res} != {canonical}", file=sys.stderr)
                    failures += 1
                    break
                samples.append(ms)
            if len(samples) == args.runs:
                med = statistics.median(samples)
                mn = min(samples)
                mx = max(samples)
                b_entry["timings_ms"][lang] = {
                    "median": round(med, 3),
                    "min": round(mn, 3),
                    "max": round(mx, 3),
                    "samples": [round(s, 3) for s in samples],
                }
                print(f"  {lang:3s}      : median={med:9.2f} ms  min={mn:9.2f} ms  max={mx:9.2f} ms", flush=True)
        summary["benchmarks"][bname] = b_entry

    if not args.check_only and summary["benchmarks"]:
        print("\n## Summary (Median ms)\n")
        header = "| Benchmark | " + " | ".join(specs[l]["label"] for l in langs) + " |"
        sep = "| :--- | " + " | ".join("---:" for _ in langs) + " |"
        print(header)
        print(sep)
        for bname, entry in summary["benchmarks"].items():
            cells = []
            for l in langs:
                t = entry["timings_ms"].get(l)
                cells.append(f"{t['median']:.2f} ms" if t else "ERR")
            print(f"| `{bname}` | " + " | ".join(cells) + " |")

    if args.json_out:
        Path(args.json_out).write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")

    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
