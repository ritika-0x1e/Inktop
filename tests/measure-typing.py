#!/usr/bin/env python3
"""How long a letter takes with each step of the faster typing, on this computer. Only for comparing the steps: a Kindle is much slower, and its display is not in it.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/measure-typing.py [step...]
"""
import importlib.util, os, statistics as st, subprocess, sys, time
steps = [int(a) for a in sys.argv[1:]] or None
if not steps:                                   # each in a program of its own, one after the other, so that they do not disturb each other
    for n in range(6): subprocess.run([sys.executable, __file__, str(n)])
    sys.exit()
sys.argv = sys.argv[:1]
import fake_kindle as fk, kindle_screen as ks
from fake_kindle import *
spec = importlib.util.spec_from_file_location("test_files", HERE + "/test-files.py")
tf = importlib.util.module_from_spec(spec); spec.loader.exec_module(tf)
os.environ.update(INKTOP_TYPING_STEP=str(steps[0]), INKTOP_TYPING_LOG=T + "/typing"); setup(); tf.content()
p = tf.start(); tf.tap("New"); time.sleep(0.8)
word = "abcdefghijklmnopqrstuvwxyz"[:20] * 2
places = {c: tf.where("key %s %s" % (l[1].split(" ")[1], c)) for l in trace() if l[1].startswith("key ") for c in [l[1].split(" ")[-1]] if len(c) == 1}
line_y = int(float(next(l for l in trace() if l[1].startswith("typed"))[3]))
page = next(n for n in processes("files.lua") if "luajit" in os.readlink("/proc/%d/exe" % n))
used = lambda n: int(read("/proc/%d/schedstat" % n).split()[0]) / 1e6


def run(gap):
    write(T + "/trace.off"); write(T + "/typing"); before = used(page), used(fk.server.pid)
    for c in word[:20]: x, y = places[c]; ks.quick(x, y + BAR); time.sleep(gap)
    time.sleep(0.5)
    os.remove(T + "/trace.off"); lines = [l.split("\t") for l in read(T + "/typing").splitlines()]; touches = [i for i, l in enumerate(lines) if l[1] == "touch"]; until, areas = [], []
    for n, i in enumerate(touches):
        part = lines[i:touches[n + 1] if n + 1 < len(touches) else None]; at = float(part[0][0])
        drawn = [l for l in part if l[1] == "drawn"]; areas += drawn
        line = next((l for l in drawn if (lambda a: a[1] <= line_y < a[1] + a[3])([int(v) for v in l[2].split()])), None)
        if line: until.append(float(line[0]) - at)
    pixels = sum(int(a[2].split()[2]) * int(a[2].split()[3]) for a in areas) / len(touches)
    return "%2d letters, letter drawn after %.1f ms, work for each: page %.1f ms, X server %.1f ms, %.1f drawings and %d pixels each" % (len(touches), st.median(until), (used(page) - before[0]) / len(touches), (used(fk.server.pid) - before[1]) / len(touches), len(areas) / len(touches), pixels)


print("step %d   slow: %s" % (steps[0], run(0.25)), flush=True); tf.press("key clear"); time.sleep(0.5); fast = run(0.03); tf.press("key delete"); time.sleep(0.3); print("         fast: %s; typed: %s" % (fast, tf.typed()), flush=True)
p.terminate()
