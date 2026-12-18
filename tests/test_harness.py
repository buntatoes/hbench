#!/usr/bin/env python3
"""Integration and harness tests for hbench Python scripts, native binaries, and installer."""

import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS_DIR = ROOT / "scripts"
sys.path.insert(0, str(SCRIPTS_DIR))

import bench_compile  # noqa: E402
import run as bench_run  # noqa: E402


class TestHbenchHarness(unittest.TestCase):
    def test_discover_benchmarks(self) -> None:
        all_b = bench_run.discover_benchmarks([], "all")
        st_b = bench_run.discover_benchmarks([], "st")
        mt_b = bench_run.discover_benchmarks([], "mt")
        self.assertEqual(len(all_b), 20)
        self.assertEqual(len(st_b), 15)
        self.assertEqual(len(mt_b), 5)
        filtered = bench_run.discover_benchmarks(["blake3"], "all")
        self.assertEqual([p.name for p in filtered], ["14_blake3", "19_mt_blake3"])

    def test_run_py_check_only_c_and_h(self) -> None:
        proc = subprocess.run(
            [
                sys.executable,
                str(SCRIPTS_DIR / "run.py"),
                "--langs",
                "c,h",
                "--only",
                "01_sieve",
                "--only",
                "17_mt_matmul",
                "--check-only",
            ],
            cwd=ROOT,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            check=False,
        )
        self.assertEqual(proc.returncode, 0, proc.stdout + "\n" + proc.stderr)
        self.assertIn("parity   : OK (RESULT=5761455:17422162)", proc.stdout)
        self.assertIn("parity   : OK (RESULT=2000000:148533203)", proc.stdout)

    def test_run_py_check_only_with_zig(self) -> None:
        if not shutil.which("zig"):
            self.skipTest("requires zig compiler in PATH")
        proc = subprocess.run(
            [
                sys.executable,
                str(SCRIPTS_DIR / "run.py"),
                "--langs",
                "c,zig,h",
                "--only",
                "01_sieve",
                "--only",
                "17_mt_matmul",
                "--check-only",
            ],
            cwd=ROOT,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            check=False,
        )
        self.assertEqual(proc.returncode, 0, proc.stdout + "\n" + proc.stderr)
        self.assertIn("parity   : OK (RESULT=5761455:17422162)", proc.stdout)
        self.assertIn("parity   : OK (RESULT=2000000:148533203)", proc.stdout)

    def test_run_py_check_only_with_alien(self) -> None:
        if not shutil.which("alien"):
            self.skipTest("requires alien compiler in PATH")
        proc = subprocess.run(
            [
                sys.executable,
                str(SCRIPTS_DIR / "run.py"),
                "--langs",
                "c,h,aln",
                "--only",
                "01_sieve",
                "--only",
                "17_mt_matmul",
                "--check-only",
            ],
            cwd=ROOT,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            check=False,
        )
        self.assertEqual(proc.returncode, 0, proc.stdout + "\n" + proc.stderr)
        self.assertIn("parity   : OK (RESULT=5761455:17422162)", proc.stdout)
        self.assertIn("parity   : OK (RESULT=2000000:148533203)", proc.stdout)

    def test_run_py_steady_mode_c_h_alien(self) -> None:
        if not shutil.which("alien"):
            self.skipTest("requires alien compiler in PATH")
        with tempfile.TemporaryDirectory(prefix="hbench_test_steady_") as td:
            out_json = Path(td) / "steady.json"
            proc = subprocess.run(
                [
                    sys.executable,
                    str(SCRIPTS_DIR / "run.py"),
                    "--steady",
                    "--langs",
                    "c,h,aln",
                    "--only",
                    "01_sieve",
                    "--only",
                    "17_mt_matmul",
                    "--warmup",
                    "1",
                    "--runs",
                    "2",
                    "--json",
                    str(out_json),
                ],
                cwd=ROOT,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
                check=False,
            )
            self.assertEqual(proc.returncode, 0, proc.stdout + "\n" + proc.stderr)
            self.assertIn("Settings : mode=steady", proc.stdout)
            self.assertIn("## Summary (Steady-State Median ms)", proc.stdout)
            self.assertIn("parity   : OK (RESULT=5761455:17422162)", proc.stdout)
            self.assertIn("parity   : OK (RESULT=2000000:148533203)", proc.stdout)
            self.assertTrue(out_json.is_file())
            import json

            data = json.loads(out_json.read_text(encoding="utf-8"))
            self.assertEqual(data["mode"], "steady")
            for bname in ("01_sieve", "17_mt_matmul"):
                for lang in ("c", "h", "aln"):
                    samples = data["benchmarks"][bname]["timings_ms"][lang]["samples"]
                    self.assertEqual(len(samples), 2)
                    self.assertTrue(all(s > 0.0 for s in samples))

        hlbench = ROOT / "build" / "hlbench"
        if hlbench.is_file():
            hproc = subprocess.run(
                [
                    str(hlbench),
                    "1",
                    "17",
                    "--steady",
                    "--langs",
                    "c,h,aln",
                    "--warmup",
                    "1",
                    "--runs",
                    "2",
                ],
                cwd=ROOT,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
                check=False,
            )
            self.assertEqual(hproc.returncode, 0, hproc.stdout + "\n" + hproc.stderr)
            self.assertIn("Settings : mode=steady", hproc.stdout)
            self.assertIn("## Summary (Steady-State Median ms)", hproc.stdout)
            self.assertIn("parity   : OK (RESULT=5761455:17422162)", hproc.stdout)
            self.assertIn("parity   : OK (RESULT=2000000:148533203)", hproc.stdout)

    def test_bench_compile_scale_parity(self) -> None:
        if not shutil.which("clang") or not shutil.which("gcc") or not shutil.which("hlc"):
            self.skipTest("requires gcc, clang, and hlc")
        with tempfile.TemporaryDirectory(prefix="hbench_test_compile_") as td:
            out_json = Path(td) / "compile.json"
            proc = subprocess.run(
                [
                    sys.executable,
                    str(SCRIPTS_DIR / "bench_compile.py"),
                    "--langs",
                    "c,clang,h,h_c",
                    "--mode",
                    "debug",
                    "--suite",
                    "scale",
                    "--scales",
                    "10",
                    "--warmup",
                    "0",
                    "--runs",
                    "1",
                    "--json",
                    str(out_json),
                ],
                cwd=ROOT,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
                check=False,
            )
            self.assertEqual(proc.returncode, 0, proc.stdout + "\n" + proc.stderr)
            self.assertIn("parity             : OK", proc.stdout)
            self.assertTrue(out_json.is_file())

    def test_hlbench_cli_and_gui_headless(self) -> None:
        hlbench = ROOT / "build" / "hlbench"
        hlbench_gui = ROOT / "build" / "hlbench-gui"
        self.assertTrue(hlbench.is_file(), "build/hlbench missing")
        self.assertTrue(hlbench_gui.is_file(), "build/hlbench-gui missing")

        ver = subprocess.run(
            [str(hlbench), "--version"],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            check=True,
        )
        self.assertIn("hlbench ", ver.stdout)

        lst = subprocess.run(
            [str(hlbench), "list"],
            cwd=ROOT,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            check=True,
        )
        self.assertIn("01_sieve", lst.stdout)
        self.assertIn("20_mt_binary_trees", lst.stdout)

        lev = subprocess.run(
            [str(hlbench), "lev", "--metric", "token", "--scope", "mt"],
            cwd=ROOT,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            check=True,
        )
        self.assertIn("Multi-Threaded (16-20)", lev.stdout)

        chk = subprocess.run(
            [str(hlbench), "check", "1", "--langs", "c,h"],
            cwd=ROOT,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            check=True,
        )
        self.assertIn("parity   : OK (RESULT=5761455:17422162)", chk.stdout)

        with tempfile.TemporaryDirectory(prefix="hbench_test_gui_") as td:
            ppm = Path(td) / "gui.ppm"
            gui_proc = subprocess.run(
                [
                    str(hlbench_gui),
                    "--dir",
                    str(ROOT),
                    "--headless",
                    str(ppm),
                    "--light",
                    "--layout",
                    "mds",
                    "--tab",
                    "1",
                ],
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
                check=True,
            )
            self.assertIn("HLBENCH_GUI_HEADLESS_OK", gui_proc.stdout)
            raw = ppm.read_bytes()
            self.assertTrue(raw.startswith(b"P6\n1280 820\n255\n"))
            self.assertEqual(len(raw), 16 + 1280 * 820 * 3)

    def test_install_script_and_desktop_registration(self) -> None:
        with tempfile.TemporaryDirectory(prefix="hbench_test_inst_") as td:
            tpath = Path(td)
            prefix = tpath / "prefix"
            xdg_data = tpath / "xdg_data"
            env = os.environ.copy()
            env["XDG_DATA_HOME"] = str(xdg_data)

            proc = subprocess.run(
                [
                    "sh",
                    str(SCRIPTS_DIR / "install.sh"),
                    "--local",
                    "--offline",
                    "--prefix",
                    str(prefix),
                ],
                cwd=ROOT,
                env=env,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
                check=False,
            )
            self.assertEqual(proc.returncode, 0, proc.stdout + "\n" + proc.stderr)
            self.assertTrue((prefix / "bin" / "hlbench").is_file())
            self.assertTrue((prefix / "bin" / "hlbench-gui").is_file())
            self.assertTrue((prefix / "share" / "hbench" / "benchmarks" / "01_sieve" / "bench.hln").is_file())

            desktop_file = xdg_data / "applications" / "hlbench-gui.desktop"
            icon_file = xdg_data / "icons" / "hicolor" / "scalable" / "apps" / "hbench.svg"
            self.assertTrue(desktop_file.is_file())
            self.assertTrue(icon_file.is_file())
            desktop_txt = desktop_file.read_text(encoding="utf-8")
            self.assertIn(f"Exec={prefix / 'bin' / 'hlbench-gui'}", desktop_txt)
            self.assertIn(f"TryExec={prefix / 'bin' / 'hlbench-gui'}", desktop_txt)

            if shutil.which("desktop-file-validate"):
                subprocess.run(
                    ["desktop-file-validate", str(desktop_file)],
                    check=True,
                    stdout=subprocess.PIPE,
                    stderr=subprocess.PIPE,
                )

            # Verify installed binary finds share/hbench/benchmarks from an unrelated cwd
            outside_env = env.copy()
            outside_env.pop("HBENCH_DIR", None)
            lst = subprocess.run(
                [str(prefix / "bin" / "hlbench"), "list"],
                cwd="/tmp",
                env=outside_env,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
                check=True,
            )
            self.assertIn("Total: 20 benchmarks", lst.stdout)


if __name__ == "__main__":
    unittest.main()
