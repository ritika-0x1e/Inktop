"""Tests saved commands on the laptop. See fake_kindle.py. The helpers for lists and the keyboard come from test-files.py.

Usage: INKTOP_TEST_LUAJIT=/path/to/luajit python3 tests/test-commands.py [part] [folder for pictures]
"""
import importlib.util
from fake_kindle import *
import fake_kindle as fk
spec = importlib.util.spec_from_file_location("test_files", HERE + "/test-files.py")
tf = importlib.util.module_from_spec(spec); spec.loader.exec_module(tf)
tap = tf.tap


def command(name, text):
    write(IK + "/commands/" + name, text)


def sleeping():
    return subprocess.run(["pgrep", "-f", "^sleep 7[123]"], capture_output=True).returncode == 0


def part_run():
    command("hello.sh", '#!/bin/sh\n# Name: Say hello\necho "hello from $0"; echo "$# words"; pwd\n')
    command("ask.sh", '#!/bin/sh\n# Name: Asks\n# Ask: Which one?\n# Confirm: yes\necho "got <$INKTOP_ANSWER>" | tee "%s/answer"\n' % T)
    command("fail.sh", "#!/bin/sh\n# Name: Fails\necho reason >&2; exit 4\n"); command("quiet.sh", "#!/bin/sh\n# Name: Quiet\ntrue\n")
    command("slow.sh", "#!/bin/sh\n# Name: Slow\n(sleep 71 & sleep 72) &\nsleep 73\n"); command("noname.sh", "#!/bin/sh\ntouch %s/noname\n" % T)
    write(US + "/evil.sh", "#!/bin/sh\n# Name: Evil\ntouch %s/evil\n" % T); command(".hidden.sh", "#!/bin/sh\n# Name: Hidden\n")
    p = tf.start("saved"); fk.picture("commands")
    names = tf.all_rows(); ok("the owner's commands, then ours", names == ["Asks", "Fails", "noname.sh", "Quiet", "Say hello", "Slow", "Network address", "Show Inktop's logs", "What fills the drive"])
    tap("Say hello"); ok("a tap runs it and shows what it said", wait(lambda: shows("Say hello", "hello from", "0 words"), 4)); fk.picture("commands-result")
    command("late.sh", "#!/bin/sh\n# Name: Late\necho late\n"); tap("Back"); time.sleep(0.4); ok("a new one shows up without a restart", "Late" in tf.all_rows())
    tap("Fails"); ok("a failure says so, with its errors", wait(lambda: shows("Fails: did not work", "reason"), 4)); tap("Back"); time.sleep(0.4)
    tap("Quiet"); ok("one that says nothing", wait(lambda: shows("It said nothing"), 4)); tap("Back"); time.sleep(0.4)
    tap("noname.sh"); ok("without a name it cannot be used", wait(lambda: shows("can't be used", "# Name:"), 4) and not os.path.exists(T + "/noname")); tap("Back"); time.sleep(0.4)
    tap("Asks"); time.sleep(0.4); ok("it asks", shows("Which one?")); tf.typing("a b'c"); press("key done", 0.3); ok("then asks to be sure", wait(lambda: shows("Are you sure?", "a b'c"), 3) and not os.path.exists(T + "/answer"))
    tap("Cancel"); time.sleep(0.4); ok("Cancel runs nothing", not os.path.exists(T + "/answer"))
    tap("Asks"); time.sleep(0.4); tf.typing("$(id);x"); press("key done", 0.3); wait(lambda: shows("Are you sure?"), 3); tap("Yes"); ok("the answer arrives as text, never as a program", wait(lambda: read(T + "/answer") == "got <$(id);x>\n", 4)); tap("Back"); time.sleep(0.4)
    tap("Slow"); ok("a slow one can be stopped", wait(lambda: shows("Working...", "Stop") and sleeping(), 4)); tap("Stop"); ok("with everything it started", wait(lambda: shows("Slow: stopped") and not sleeping(), 4)); tap("Back"); time.sleep(0.4)
    tap("Slow"); wait(sleeping, 4); computer(True); ok("a computer takes the drive: it ends", wait(lambda: shows("in use by a computer") and not sleeping(), 4)); computer(False); ok("and the list comes back", wait(lambda: shows("A tap runs it"), 4))
    tap("Slow"); wait(sleeping, 4); tap("Stop"); wait(lambda: shows("stopped"), 3); tap("Back"); tap("Close"); ok("Close closes it", p.wait(4) == 0)
    ok("nothing from outside the folder ran", not os.path.exists(T + "/evil"))


def part_builtin():
    stub("ifconfig", "printf 'lo        Link\\n  inet addr:127.0.0.1\\nwlan0     Link\\n          inet addr:192.0.2.7  Bcast:192.0.2.255\\n'")
    write(US + "/documents/big one.bin", b"x" * 3000000); write(TMP + "/inktop-test.log", "a line of it\n")
    p = tf.start("saved")
    tap("Network address"); ok("the address", wait(lambda: shows("Test network", "wlan0: 192.0.2.7"), 4) and not shows("127.0.0.1")); tap("Back"); time.sleep(0.4)
    tap("Show Inktop's logs"); ok("the logs", wait(lambda: shows("inktop-test.log", "a line of it"), 4)); tap("Back"); time.sleep(0.4)
    tap("What fills the drive"); ok("the largest folders", wait(lambda: shows("documents"), 4) and " 2.9 " in read(T + "/trace")); fk.picture("commands-drive"); tap("Back"); tap("Close"); p.wait(4)
    shutil.rmtree(IK + "/commands"); p = tf.start("saved"); ok("an empty list says where to put them", shows("inktop/commands")); tap("Close"); p.wait(4)


parts = {"run": part_run, "builtin": part_builtin}
if __name__ == "__main__":
    run_parts(parts)
