#!/usr/bin/env python3
"""How much Remote's page works while nothing changes, and that it still notices everything. With the real connect.sh, on a computer, not on a Kindle.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-remote-idle.py [on|off]
"""
import os, subprocess, time
import fake_kindle as fk
from fake_kindle import *

STATE = TMP + "/inktop-remote.state"
MOST = 50                                       # milliseconds of processor time in 30 s. Now 10 to 40, before the change 60 to 120, on the same computer
uptime = lambda: float(read("/proc/uptime").split()[0])
asked = lambda: read(T + "/asked").count("x")


def used(pid):                                  # with the programs it started
    return sum(map(int, read("/proc/%d/stat" % pid).rsplit(")", 1)[1].split()[11:15])) * 1000 // os.sysconf("SC_CLK_TCK")


def state(name, **values):
    values = {**dict(address="192.0.2.10", wifi="In the state", laptops=0, ends=END - 5000, minutes=30, link="wifi", until=END), **values}
    write(STATE + ".new", "at=%s\nstate=%s\npid=%d\n" % (uptime(), name, helper.pid) + "".join("%s=%s\n" % v for v in values.items()))
    os.rename(STATE + ".new", STATE)


def network(name, n):
    write(T + "/network", name + "\n"); write(T + "/root/proc/net/route", "wlan0 %d\n" % n)


def shown_after(change, *words):                # seconds until the page shows it
    at = time.time(); change()
    return time.time() - at if wait(lambda: shows(*words), 5) else 99


def start(name):
    global helper, END, page
    END = int(uptime()) + 6800
    helper = subprocess.Popen(["sh", "-c", "while :; do sleep 1; done", "connect.sh"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    stub("ifconfig", "echo inet addr:192.0.2.10"); stub("iwgetid", 'echo x >> "%s/asked"; cat "%s/network"' % (T, T))
    network("First network", 1); state(name)
    page = subprocess.Popen(["sh", IK + "/ui/open.sh", "remote"])
    wait(lambda: shows("Remote is " + name)); time.sleep(3)
    before, a = used(page.pid), asked(); time.sleep(30); ms, a = used(page.pid) - before, asked() - a
    print("     %d ms in 30 s, the Wi-Fi's name asked for %d times" % (ms, a))
    ok("%s: at most %d ms in 30 s with nothing changing" % (name, MOST), ms <= MOST)
    return a


def end():
    page.kill(); page.wait(); helper.poll() is None and helper.kill(); helper.wait()
    ok("nothing was written to the error log", read(TMP + "/inktop-ui.log") == "")


def part_on():
    ok("on: the Wi-Fi's name is never asked for", start("on") == 0 and shows("In the state"))
    s = shown_after(lambda: state("on", laptops=1, ends=""), "Connected\t1 laptop"); ok("a laptop connects: shown after %.1f s" % s, s <= 2)
    s = shown_after(lambda: write(IK + "/keys/authorized_keys", "ssh-ed25519 AAAA study\n"), "Allowed laptops\t1"); ok("a laptop is allowed: shown after %.1f s" % s, s <= 2.5)
    clock = lambda s: time.strftime("%H:%M", time.localtime(time.time() + END - uptime() + s))
    write(T + "/trace.shift", "7200"); ok("the clock is changed: the end follows", wait(lambda: any(shows("Turns off at " + clock(7200 + d)) for d in (-1, 0, 1)), 2.5))
    s = shown_after(lambda: (helper.kill(), helper.wait()), "Remote is off"); ok("the monitor died: noticed, and off after %.1f s" % s, s <= 4)
    end()


def part_off():
    ok("off: the Wi-Fi's name is asked for once at most", start("off") <= 1 and shows("First network"))
    s = shown_after(lambda: network("Second network", 2), "Second network"); ok("another network: shown after %.1f s" % s, s <= 2)
    network("", 3); time.sleep(2); write(T + "/network", "Late name\n"); ok("a name that comes late is seen too", wait(lambda: shows("Late name"), 6))
    a = asked(); time.sleep(3); ok("and then it is quiet again", asked() == a)
    s = shown_after(lambda: state("problem", reason="Broken.", hint=""), "did not start", "Broken."); ok("a problem: shown after %.1f s" % s, s <= 2)
    end()


if __name__ == "__main__":
    fk.logs.append(TMP + "/inktop-ui.log")
    run_parts({"on": part_on, "off": part_off})
