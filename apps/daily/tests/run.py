"""Runs every test:  python3 run.py [--jobs N]
Each test_*.py is a program of its own, so some run side by side. One alone: python3 test_data.py, with -v for the names."""

import argparse
import os
import re
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("--jobs", type=int, default=min(4, max(1, (os.cpu_count() or 2) // 2)))
jobs = parser.parse_args().jobs


def run(file):
    start = time.monotonic()
    done = subprocess.run([sys.executable, str(file)], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    found = re.search(r"^Ran (\d+) tests?", done.stdout, re.M)
    return file.stem, done.returncode, int(found[1]) if found else 0, time.monotonic() - start, done.stdout


total, bad = 0, 0
with ThreadPoolExecutor(jobs) as pool:
    for name, code, count, seconds, output in pool.map(run, sorted(Path(__file__).resolve().parent.glob("test_*.py"))):
        # No test at all is also wrong.
        failed = code != 0 or count == 0
        total, bad = total + count, bad + failed
        print(f"{'FAILED' if failed else 'ok':6} {count:4} tests {seconds:6.1f} s  {name}", flush=True)
        if failed:
            print(output, flush=True)
print(f"{total} tests, " + (f"{bad} files FAILED" if bad else "all passed"))
sys.exit(1 if bad or not total else 0)
