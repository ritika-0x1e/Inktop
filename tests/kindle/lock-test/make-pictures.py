#!/usr/bin/env python3
"""Makes the pictures of the Lock Test out of the approved design: its screens 01 (battery, light and dark), 21 and 22 (charging, on a light and on a dark picture).
Nothing is drawn here. Only what the test itself writes is left out: "Last synced" in 01, and the time in 21 and 22.

Usage: tests/kindle/lock-test/make-pictures.py          Needs google-chrome and Pillow. Run it again when the design changes.
"""
import hashlib, os, re, subprocess, sys, tempfile
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DESIGN = HERE + "/../../../docs/design/daily-kindle/daily-kindle-design.html"
SHA = "94ef8fb383ca080dc8066a49a905668b688e3e83c5ec5a0cb908e1c737fe95ea"
SCREENS = {"battery-light": ("01-lock-battery-light", 1072, 1448), "battery-dark": ("01-lock-battery-dark", 1072, 1448),
           "charging-light": ("21-charging-light-picture", 1448, 1072), "charging-dark": ("22-charging-dark-picture", 1448, 1072)}

data = open(DESIGN, "rb").read()
hashlib.sha256(data).hexdigest() == SHA or sys.exit("This is not the approved design.")
page = data.decode()
head = page[:page.index("<body>")]
with tempfile.TemporaryDirectory() as t:
    for name, (screen, w, h) in SCREENS.items():
        at = page.index('id="%s"' % screen)
        part = page[page.rindex("<div", 0, at):page.index("</section>", at)]
        css = "body{padding:0!important;background:none!important;width:%dpx!important}.f{zoom:1!important}.ls1,.tm{visibility:hidden}" % w
        open(t + "/p.html", "w").write(head + "<style>" + css + "</style><body>" + part)
        subprocess.run(["google-chrome", "--headless=new", "--disable-gpu", "--no-first-run", "--user-data-dir=" + t + "/chrome", "--hide-scrollbars", "--force-device-scale-factor=1",
                        "--window-size=%d,%d" % (w, h), "--screenshot=" + t + "/p.png", "file://" + t + "/p.html"], check=True, capture_output=True, timeout=60)
        im = Image.open(t + "/p.png").convert("L")
        im.size == (w, h) or sys.exit("%s has the size %s" % (name, im.size))
        im.point([round(v / 17) * 17 for v in range(256)]).save(HERE + "/" + name + ".png", optimize=True)          # the 16 greys of the glass
        print(name, im.size, os.path.getsize(HERE + "/" + name + ".png"))
