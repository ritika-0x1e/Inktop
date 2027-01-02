#!/usr/bin/env python3
"""Runs the Lock Test, tests/kindle/Lock Test.sh, on a computer. It proves nothing about the lock screen of a real Kindle: Amazon's lock screen, eips, powerd and sleep are stand-ins
that only write down what they are asked. It checks that the test refuses when it should, that Amazon's lock screen is always switched on again, and what goes into the log.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-lock.py [part] [folder for pictures]
"""
import io, os, re, shutil, signal, subprocess, time
from PIL import Image
import fake_kindle as fk, kindle_screen as ks
from fake_kindle import *

SCRIPT = HERE + "/kindle/Lock Test.sh"
OWN, KEPT, LINES = IK + "/state/lock-test", IK + "/state/lock-test.log", TMP + "/inktop-lock-test.log"
WATCH, RUN, MARK, SIGN = TMP + "/inktop-lock-watch", TMP + "/inktop-lock-test", TMP + "/inktop-lock-mark", T + "/root/var/local/system/userpasswdenabled"
logs += [TMP + "/inktop-lock-error.log", KEPT, LINES]
ON, OFF = "com.lab126.blanket load screensaver", "com.lab126.blanket unload screensaver"


def log(): return read(KEPT) + read(LINES + ".part") + read(LINES)
def sets(): return [l for l in read(T + "/set").splitlines() if "blanket" in l]
def painted(): return read(T + "/eips").splitlines()
def files(): return {os.path.join(r, f): open(os.path.join(r, f), "rb").read() for r, _, fs in os.walk(US) for f in fs}
def note_shows(text): return wait(lambda: text in read(T + "/trace"), 6)
def tap(label, pause=0.6): press(label if "|" in label or not label[0].isdigit() else "next|" + label, pause); time.sleep(0.25)
def shown(*words, seconds=6): return wait(lambda: shows(*words), seconds)


def prepare():
    os.makedirs(OWN, exist_ok=True)
    for f in ("DMSerifDisplay-Regular", "Inter-Regular", "Inter-Bold"): shutil.copy(ROOT + "/apps/daily/kindle/fonts/" + f + ".ttf", OWN)
    for f in ("battery-light", "battery-dark", "charging-light", "charging-dark"): shutil.copy(HERE + "/kindle/lock-test/" + f + ".png", OWN)
    write(IK + "/connect.sh", '#!/bin/sh\ncat "%s/remote" 2>/dev/null || echo off\n' % T)
    write(IK + "/home/home.sh", '#!/bin/sh\necho "home $*" >> "%s/opened"\n' % T)
    stub("eips", 'echo "$*" >> "%s/eips"; for f; do :; done; [ ! -f "$f" ] || cp "$f" "%s/glass.png"; cat "%s/eips.fails" 2>/dev/null && exit 1; exit 0' % (T, T, T))
    stub("lipc-set-prop", 'echo "$*" >> "%s/set"; case "$*" in *blanket*load*) [ ! -f "%s/no-${2}" ] ;; *rtcWakeup*) [ ! -f "%s/no-timer" ] ;; esac' % (T, T, T))
    stub("curl", 'while [ $# -gt 1 ]; do case "$1" in -o) out="$2" ;; esac; echo "$1" >> "%s/curl"; shift; done; echo "$1" >> "%s/curl"\n[ -f "%s/no-net" ] && { printf 000; exit 6; }\n' % (T, T, T) +
         'case "$out" in *answer1) printf 404 ;; *) printf \'{"data":{"activeDailyCodingChallengeQuestion":{"date":"2027-01-02"}}}\' > "$out"; printf 200 ;; esac')
    os.environ.update(INKTOP_LOCK_SLEPT=T + "/slept", INKTOP_LOCK_LOOK="0.25", INKTOP_TEST_CLOCK=T + "/clock")
    write(T + "/slept", "0"); write(T + "/clock", "2026-12-27 21:02")


def start(wait_for="No passcode"):
    for f in ("/trace", "/trace.drawn"): os.path.exists(T + f) and os.remove(T + f)
    p = subprocess.Popen(["sh", SCRIPT], stdin=subprocess.DEVNULL, start_new_session=True)
    if wait_for:
        ok("the page opens", shown(wait_for, seconds=12)); ks.shrink(); time.sleep(0.6)
    return p


def go():                                       # open it and say that there is no passcode
    p = start(); tap("row|No passcode"); ok("the list of parts shows", shown("1  Look", "9  Night without", "Way B", "Remove", "Close")); return p


def ended(p, seconds=10):
    try: p.wait(seconds)
    except subprocess.TimeoutExpired: return False
    return wait(lambda: not processes("inktop-lock"), 5) and not os.path.exists(RUN) and not os.path.exists(WATCH)


def close(p): tap("Close"); ok("it ends and leaves nothing running and no files in /tmp", ended(p))


def refused(what, text):
    p = start(None)
    ok(what + ": it says so", note_shows(text)); time.sleep(0.6)
    ks.shrink(); tap("Close", 1.1); p.wait(8)
    ok("  and nothing ran", not processes("lock-test") and not painted() and not sets() and not os.path.exists(RUN) and not os.path.exists(WATCH))


def part_refuse():
    prepare()
    write(T + "/root/etc/prettyversion.txt", "Kindle 5.16.0 (1 2)\n"); refused("another firmware", "not been tested"); write(T + "/root/etc/prettyversion.txt", "Kindle 5.15.1.1 (1 2)\n")
    computer(1, False); before = files(); refused("a computer has the drive", "Eject it there"); ok("  and the drive was not written to", files() == before); computer(0, False)
    write(T + "/remote", "on\n"); refused("Remote is on", "Remote is on"); os.remove(T + "/remote")
    koreader(1); refused("KOReader or Verso runs", "KOReader or Verso"); koreader(0)
    os.rename(OWN + "/Inter-Bold.ttf", T + "/away"); refused("a font is missing", "Inter-Bold.ttf is missing"); os.rename(T + "/away", OWN + "/Inter-Bold.ttf")
    write(SIGN); p = start("seems to have a passcode")
    ok("the sign of a passcode: no way to go on", not shows("No passcode") and not shows("1  Look")); fk.picture("lock-passcode-found"); close(p); os.remove(SIGN)
    p = start(); fk.picture("lock-passcode"); time.sleep(3)
    ok("no answer: nothing runs", not shows("1  Look") and not painted() and not sets()); lock(1); time.sleep(1.5); lock(0)
    ok("  not even when it locks", not painted() and not sets()); close(p)
    p = start(); tap("row|Yes, or not sure"); ok("'Yes, or not sure' ends it", ended(p) and "passcode: yes or not sure" in log() and not painted() and not sets())
    p = go()
    write(T + "/remote", "on\n"); tap("next|1"); ok("Remote turned on later: a part does not start", shown("Remote is on. Turn it off") and not shows("free\tgreys")); os.remove(T + "/remote")
    computer(1); tap("row|4"); ok("the drive taken later: a part does not start", shown("Eject it there")); computer(0)
    tap("grey|Way B"); ok("way B is not open before way A has failed", shown("Way B is only for when Lock has failed") and not shows("Do not run"))
    close(p); ok("nothing was ever asked of Amazon's lock screen", not sets())


def answers(*given):
    for a in given: tap("row|" + a)


def part_look():
    prepare(); p = go(); fk.picture("lock-list")
    tap("next|1"); ok("Look shows greys, stripes and three fonts", shown("free\tgreys", "free\tstripes", "font DMSerif", "font Inter-Regular", "font Inter-Bold")); time.sleep(0.5)
    im = fk.picture("lock-look-light"); y = where("greys")[1] + BAR
    found = [im.getpixel((56 + 120 * (n % 8) + 60, y + (-60 if n < 8 else 60))) for n in range(16)]; ok("16 greys as they should be: %s" % found, all(abs(v - 17 * n) <= 1 for n, v in enumerate(found)))
    write(T + "/prop.epdcMode", "Y8INV\n"); event("winmgr", "nightModeStateChanged 1"); ok("dark mode is followed", shown("Dark mode")); time.sleep(0.8)
    im = fk.picture("lock-look-dark"); found = [im.getpixel((56 + 120 * (n % 8) + 60, y + (-60 if n < 8 else 60))) for n in range(16)]; ok("the same greys in dark mode: %s" % found, all(abs(v - 17 * n) <= 1 for n, v in enumerate(found)))
    write(T + "/prop.epdcMode", "Y8\n"); event("winmgr", "nightModeStateChanged 0"); shown("Light mode")
    tap("Questions"); ok("then it asks", shown("Are all 16 greys different?")); answers("Yes", "No", "Yes")
    ok("the answers are in the log", all(w in log() for w in ("different? Yes", "clean? No", "right? Yes", "font Inter-Bold: loaded", "finished: look A")))
    tap("next|2"); event("powerd", "charging 1"); write(T + "/prop.isCharging", "1\n"); time.sleep(6); ok("Charger shows what came", shows("isCharging says 1", "charging 1")); fk.picture("lock-charger")
    tap("Back"); ok("the events are in the log", "event: charging 1" in log() and "isCharging: 1" in log() and "charger: stopped" in log())
    tap("row|3"); ok("Network shows both answers", shown("www.googleapis.com: HTTP 404", "leetcode.com: HTTP 200, the question of the day came")); fk.picture("lock-network")
    asked = read(T + "/curl"); ok("  asked only over https, with certificates checked", "--proto" in asked and "-k" not in asked.split() and "--insecure" not in asked)
    write(T + "/no-net"); tap("Back"); tap("row|3"); ok("  and says when no answer came", shown("www.googleapis.com: no answer, curl says 6", "no question of the day"))
    tap("Back"); ok("what is done says so", shows("1  Look|Done", "3  Network|Done") and shows("next|2  Charger")); close(p)
    p = go(); ok("the next start knows what is done", shows("1  Look|Done", "next|2  Charger")); close(p)
    ok("no home path, network name or address in the log", not re.search(r"Test network|/home/|\d+\.\d+\.\d+\.\d+", log().replace(T, "")))


def glass(): return Image.open(T + "/glass.png")


def part_wayA():
    prepare(); before = {k: v for k, v in files().items() if "/state/" not in k}; p = go()
    tap("row|4"); ok("Lock says what to do", shown("Press the power button now", seconds=10)); fk.picture("lock-armed"); lock(1)
    ok("the first picture at once", wait(lambda: len(painted()) == 1, 1.5)); ok("four of them, after 0, 1, 3 and 10 s", wait(lambda: len(painted()) == 4, 12) and all(l.startswith("-f -g ") for l in painted()))
    im = glass(); ok("the PNG is whole, 8 bits of grey and as large as the screen: %s %s" % (im.mode, im.size), im.mode == "L" and im.size == (1072, 1448)); im.load()
    want = Image.open(OWN + "/battery-light.png").convert("L"); ok("  it is the design's picture", im.crop((0, 0, 1072, 1360)).tobytes() == want.crop((0, 0, 1072, 1360)).tobytes())
    ok("  with a number at the bottom", min(im.crop((800, 1360, 1030, 1410)).getdata()) < 40); fk.PICTURES and im.save(fk.PICTURES + "/lock-glass-light.png")
    lock(0); ok("after unlocking it asks", shown("What was on the lock screen in the end?")); ok("the log says when each one was painted", wait(lambda: all("painted %d, dashboard, after %d s, full: eips ended with 0" % q in log() for q in ((1, 0), (2, 1), (3, 3), (4, 10))), 3))
    answers("Our picture", "Yes", "4", "No", "Yes", "Yes"); ok("the good answers leave way B closed", shown("4  Lock|Done") and "way A does not keep" not in log())
    # dark mode
    write(T + "/prop.epdcMode", "Y8INV\n"); event("winmgr", "nightModeStateChanged 1"); time.sleep(0.8); tap("row|4"); shown("Press the power button now", seconds=10); n = len(painted()); lock(1); wait(lambda: len(painted()) > n, 2); time.sleep(0.3)
    want = Image.open(OWN + "/battery-dark.png").convert("L").point(lambda v: 255 - v); ok("dark mode: the dark picture, handed over turned round", glass().crop((0, 0, 1072, 1360)).tobytes() == want.crop((0, 0, 1072, 1360)).tobytes())
    lock(0); shown("What was on"); write(T + "/prop.epdcMode", "Y8\n"); event("winmgr", "nightModeStateChanged 0"); time.sleep(0.8)
    answers("Amazon's", "No", "Not looked", "Not tried", "Not looked", "Yes"); ok("the bad answers open way B", shown("Next: way B") and "way A does not keep the picture" in log())
    # from the home
    tap("row|5"); ok("from the home: the home is opened", wait(lambda: "home open" in read(T + "/opened"), 12)); n = len(painted()); lock(1); ok("  it paints while its page is away", wait(lambda: len(painted()) > n, 2)); lock(0)
    ok("  the page comes back and asks", shown("was the home back", seconds=25)); time.sleep(0.5); ok("  and it is really on the screen", min(ks.look().crop((60, 110, 500, 180)).getdata()) < 60); answers("Yes")
    tap("row|4"); shown("Press the power button now", seconds=10); tap("Stop"); ok("Stop: nothing is painted any more", shown("Nothing was locked")); n = len(painted()); lock(1); time.sleep(1.5); lock(0); ok("  also when it locks then", len(painted()) == n)
    close(p); ok("way A never touched Amazon's lock screen", not sets() and "preventScreenSaver" not in read(T + "/set"))
    ok("nothing else on the drive changed", {k: v for k, v in files().items() if "/state/" not in k} == before)


def part_clock():
    prepare(); p = go(); tap("row|6"); shown("Press the power button now", seconds=10); lock(1); wait(lambda: len(painted()) == 1, 2)
    write(T + "/prop.isCharging", "1\n"); ok("plugged in: the clock comes", wait(lambda: "clock, minute 1" in log(), 9)); time.sleep(0.3)
    im = glass(); back = im.rotate(90, expand=True); fk.PICTURES and back.save(fk.PICTURES + "/lock-clock-light.png")
    want = Image.open(OWN + "/charging-light.png").convert("L"); ok("  upright when the Kindle lies on its side", im.size == (1072, 1448) and back.crop((0, 480, 1448, 1072)).tobytes() == want.crop((0, 480, 1448, 1072)).tobytes() and min(back.crop((400, 120, 1050, 420)).getdata()) < 10)
    n = len(painted()); time.sleep(3); ok("  the same minute is painted once", len(painted()) <= n + 3 and log().count("clock, minute") == 1)
    for m in range(3, 14):
        write(T + "/clock", "2026-12-27 21:%02d" % m); wait(lambda: "clock, minute %d," % (m - 1) in log(), 4)
    lines = [l for l in log().splitlines() if "clock, minute" in l]; ok("each minute once: %d" % len(lines), len(lines) == 12)
    ok("  the first 10 quick, then with a full update", ", full" in lines[0] and all(", full" not in l for l in lines[1:10]) and all(", full" in l for l in lines[10:]))
    write(T + "/prop.isCharging", "0\n"); ok("unplugged: the dashboard comes back", wait(lambda: "dashboard, unplugged" in log(), 9)); lock(0); ok("it asks", shown("Did the clock come"))
    answers("Yes", "Yes", "Fine", "Too much", "No", "Yes"); ok("  and keeps the answers", shown("6  Charging clock|Done")); close(p)


def part_wake():
    prepare(); p = go(); tap("row|7"); shown("Press the power button now", seconds=10); lock(1); wait(lambda: len(painted()) == 4, 13); time.sleep(3.5)
    event("powerd", "readyToSuspend 5"); ok("the timer is asked for, in seconds", wait(lambda: "rtcWakeup" in read(T + "/set"), 3)); asked = [l for l in read(T + "/set").splitlines() if "rtcWakeup" in l][-1]; print("     " + asked)
    ok("  for the rest of the hour, as a number", re.fullmatch(r"-i com.lab126.powerd rtcWakeup 35\d\d", asked)); ok("  asked and accepted are two lines", wait(lambda: "timer: asked for" in log() and "timer: accepted" in log(), 2))
    write(T + "/slept", "1200"); ok("woken early: it says so", wait(lambda: "before the time that was asked" in log(), 4)); n = len(painted()); time.sleep(1.5); ok("  and the picture stays", len(painted()) == n)
    event("powerd", "readyToSuspend 5"); wait(lambda: read(T + "/set").count("rtcWakeup") == 2, 3); ok("  the timer is set anew, for what is left", re.search(r"rtcWakeup 23\d\d$", read(T + "/set").strip()))
    write(T + "/slept", "3600"); ok("woken by the timer, and drawn", wait(lambda: "at the time that was asked" in log() and "hour 1" in log(), 5)); fk.PICTURES and glass().save(fk.PICTURES + "/lock-glass-hour.png")
    time.sleep(3.5); write(T + "/no-timer"); event("powerd", "readyToSuspend 5"); ok("a refused timer is in the log", wait(lambda: "timer: refused, 1" in log(), 3))
    write(T + "/prop.battLevel", "84\n"); lock(0); ok("the end is summed up", wait(lambda: re.search(r"unlocked: wake, way A, after .*battery 87 to 84, woke 2 times, timer accepted 2 times, painted 5 times", log()), 4)); answers("Yes")
    # the night without
    tap("row|9"); shown("Press the power button now", seconds=10); lock(1); time.sleep(11.5); n, m = len(read(T + "/set")), len(log()); event("powerd", "readyToSuspend 5"); write(T + "/slept", "30000"); time.sleep(3)
    ok("the night without: no timer, nothing logged, nothing painted", len(read(T + "/set")) == n and len(log()) == m and not log().count("hour 2")); lock(0)
    ok("  only the end, and no question", wait(lambda: "unlocked: still" in log() and "finished: still A" in log(), 4)); close(p)


def way_b():                                    # a log that says way A failed, and way B chosen
    write(KEPT, "2027-01-02 10:00:00 way A does not keep the picture\n"); p = go(); ok("next is way B", shown("Next: way B", "next|Way B")); tap("next|Way B"); ok("it asks first", shown("Amazon's lock screen is switched off while the test runs", "Do not run", "Run")); return p


def begin_b(part="4"): tap(part); ok("a part begins", shown("ress the power button", seconds=10)); ok("  Amazon's is off, and the mark is there", sets()[-1] == OFF and os.path.exists(MARK))


def part_wayB():
    prepare(); p = way_b(); fk.picture("lock-way-b"); time.sleep(2); ok("no answer: nothing is switched off", not sets()); tap("row|Do not run"); ok("'Do not run' switches nothing off", shown("Way A") and not sets())
    tap("next|Way B"); tap("row|Run"); ok("'Run' alone switches nothing off yet", shown("Way B: our own window") and not sets())
    begin_b("next|4"); order = read(T + "/set"); lock(1); ok("our window shows the picture", shown("free\tpicture 1")); time.sleep(0.8)
    im = fk.picture("lock-window"); print("     window: " + next(l for l in log().splitlines() if "in our window" in l)); want = Image.open(OWN + "/battery-light.png").convert("L")
    ok("  as the design has it", im.crop((0, 200, 1072, 1350)).tobytes() == want.crop((0, 200, 1072, 1350)).tobytes()); ok("  and nothing with eips", not painted())
    x = ks.look().tobytes(); ks.tap(500, 700); ks.tap(300, 1400); time.sleep(0.5); ok("taps on it do nothing", ks.look().tobytes() == x)
    lock(0); ok("unlocked: Amazon's is on again", wait(lambda: sets()[-1] == ON, 4) and not os.path.exists(MARK)); ok("  and it asks, without the number", shown("What was on the lock screen")); answers("Our picture", "Yes", "No", "Yes", "Yes")
    ok("way B has its own 'Done'", shown("4  Lock|Done") and "finished: lock B" in log())
    begin_b("next|5"); wait(lambda: "home open" in read(T + "/opened"), 12); lock(1); ok("from the home: our window comes to the front", wait(lambda: "painted 1" in log().split("ready: home")[1], 3)); lock(0); ok("  Amazon's is on again", wait(lambda: sets()[-1] == ON, 4)); ok("  the page comes back", shown("was the home back", seconds=25)); answers("Yes")
    begin_b("next|6"); tap("Stop"); ok("Stop: on again", wait(lambda: sets()[-1] == ON and not os.path.exists(MARK), 4))
    begin_b("next|6"); q = int(read(WATCH + "/test").split()[0]); os.kill(q, signal.SIGTERM); ok("ended from outside: on again", ended(p) and sets()[-1] == ON and not os.path.exists(MARK)); ok("never more off than on: %s" % sets(), sets().count(OFF) == sets().count(ON))


def part_refuseB():
    prepare(); p = way_b(); tap("row|Run"); write(T + "/no-unload"); tap("next|4"); ok("the Kindle refuses to switch it off: the part does not run", shown("refused to switch off", seconds=10)); ok("  and it is switched on, to be sure", sets()[-1] == ON and not os.path.exists(MARK)); os.remove(T + "/no-unload")
    n = len(sets()); os.kill(int(read(WATCH + "/pid")), signal.SIGKILL); time.sleep(0.5); tap("next|4"); ok("without its watcher nothing is switched off", shown("The watcher does not run", seconds=10) and len(sets()) == n); close(p)
    p = go(); tap("next|Way B"); tap("row|Run"); begin_b("next|4"); write(T + "/no-load"); lock(1); time.sleep(1); lock(0); ok("it cannot be switched on again: the page says so", shown("could not be switched on again", seconds=12) and os.path.exists(MARK))
    tap("Close"); ok("  and after Close too", shown("Hold the power button", seconds=15)); time.sleep(0.5); os.remove(T + "/no-load"); ok("  the watcher goes on, and does it as soon as it works", wait(lambda: not os.path.exists(MARK) and sets()[-1] == ON, 12))
    ks.shrink(); tap("Close", 1.1); p.wait(8); ok("  then nothing is left", wait(lambda: not processes("inktop-lock") and not os.path.exists(WATCH), 8))


def crash(what, act, b=True, seconds=14):
    os.path.exists(T + "/set") and os.remove(T + "/set"); lock(0, False); p = go()
    if b: tap("next|Way B"); tap("row|Run"); begin_b("next|4")
    else: tap("row|4"); shown("Press the power button now", seconds=10)
    lock(1); time.sleep(1.2); q = int(read(WATCH + "/test").split()[0]); act(p, q)
    if b: ok(what + ": Amazon's lock screen is on again", wait(lambda: sets()[-1] == ON and not os.path.exists(MARK), seconds)); ok("  once", sets().count(ON) == 1)
    else: ok(what + ": it ends, and nothing of Amazon's was touched", wait(lambda: not processes("test.lua"), seconds) and not sets())
    try: p.wait(8)
    except subprocess.TimeoutExpired: pass
    ok("  nothing is left running or in /tmp", wait(lambda: not processes("inktop-lock") and not os.path.exists(RUN) and not os.path.exists(WATCH), 8)); return p


def part_crash():
    prepare(); write(KEPT, "2027-01-02 10:00:00 way A does not keep the picture\n")
    crash("a crash", lambda p, q: os.kill(q, signal.SIGKILL)); ok("  the log says so", "the test ended by itself with 137" in log())
    def both(p, q): os.kill(p.pid, signal.SIGKILL); os.kill(q, signal.SIGKILL)
    crash("the test and its script killed", both); ok("  by the watcher", "switched on again (watcher: the test was gone)" in log())
    crash("a hang", lambda p, q: os.kill(q, signal.SIGSTOP)); ok("  by the watcher, which ends it", "the test hangs and is ended" in log())
    crash("a crash in way A", lambda p, q: os.kill(q, signal.SIGKILL), False)
    crash("a hang in way A", lambda p, q: os.kill(q, signal.SIGSTOP), False)


def part_all_killed():
    prepare(); write(KEPT, "2027-01-02 10:00:00 way A does not keep the picture\n"); p = go(); tap("next|Way B"); tap("row|Run"); begin_b("next|4")
    w, q = int(read(WATCH + "/pid")), int(read(WATCH + "/test").split()[0])
    for n in (w, p.pid, q): os.kill(n, signal.SIGKILL)
    p.wait(); time.sleep(2); ok("test, script and watcher killed: the mark stays", os.path.exists(MARK) and sets() == [OFF])
    write(T + "/root/etc/prettyversion.txt", "Kindle 5.16.0 (1 2)\n"); r = start(None); ok("the next start switches Amazon's on first, before it even looks at the device", wait(lambda: sets()[-1] == ON and not os.path.exists(MARK), 5)); ok("  and then refuses", note_shows("not been tested")); time.sleep(0.6); ks.shrink(); tap("Close", 1.1); r.wait(8)
    write(T + "/root/etc/prettyversion.txt", "Kindle 5.15.1.1 (1 2)\n"); p = go(); r = start(None); ok("opened twice: the first one is ended", p.wait(15) is not None and note_shows("was still running")); time.sleep(0.6); ks.shrink(); tap("Close", 1.1); r.wait(8); ok("  and nothing is left", not processes("inktop-lock") and not os.path.exists(WATCH))


def part_drive():
    prepare(); p = go(); tap("row|4"); shown("Press the power button now", seconds=10); time.sleep(1); computer(1); time.sleep(0.5); before = files(); lock(1); ok("the drive taken while it runs: it goes on", wait(lambda: len(painted()) == 4, 13)); lock(0); shown("What was on"); answers("Our picture", "Yes", "4", "No", "Yes", "Yes"); time.sleep(16)
    ok("  nothing is written to the drive", files() == before); ok("  the lines wait in /tmp", "finished: lock A" in read(LINES)); tap("Remove"); tap("row|Delete them"); ok("  Remove waits too", shown("Eject it there first") and os.path.exists(OWN)); computer(0); tap("row|Keep them")
    ok("free again: the lines come", wait(lambda: "finished: lock A" in read(KEPT) and "a computer has it" in read(KEPT), 20)); ok("  each only once", read(KEPT).count("finished: lock A") == 1)
    write(IK + "/state/kept", "another one's file"); tap("Remove"); fk.picture("lock-remove"); tap("row|Delete them"); ok("Remove ends the test", ended(p)); ok("  the log, fonts and pictures are gone", not os.path.exists(KEPT) and not os.path.exists(OWN) and not os.path.exists(LINES)); ok("  other files stay", read(IK + "/state/kept") == "another one's file" and os.path.exists(IK + "/lib/common.sh"))
    prepare(); p = go(); computer(1); close(p); ok("closed while a computer has the drive: the lines stay in /tmp", "closed" in read(LINES)); computer(0, False); p = go(); close(p); ok("  and the next start brings them to the drive", read(KEPT).count(" closed") == 2 and not read(LINES))


run_parts({n[5:]: f for n, f in list(globals().items()) if n.startswith("part_")}, most=4)
