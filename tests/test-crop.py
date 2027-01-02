#!/usr/bin/env python3
"""The shared part of Crop, without a screen: the frame's arithmetic, and the program that cuts a picture. The pages themselves are in test-draw-app.py and test-gallery.py.

INKTOP_TEST_LUAJIT=/path/to/luajit tests/test-crop.py
"""
import os, random, shutil, subprocess, sys, tempfile
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB, LUA = ROOT + "/kindle/inktop/lib", os.environ.get("INKTOP_TEST_LUAJIT") or sys.exit("Set INKTOP_TEST_LUAJIT")
T, failed = tempfile.mkdtemp(), []
JPEG = dict(quality=95, subsampling=0)


def ok(what, good):
    print(("ok    " if good else "FAIL  ") + what, flush=True)
    good or failed.append(what)


FRAME = r"""
package.path = "%s/?.lua"
local frame = require("frame")
math.randomseed(5)
local R, bad, seen = math.random, {}, {}
local function wrong(what) bad[what] = (bad[what] or 0) + 1 end
local sizes = { { 1072, 1259 }, { 1072, 1448 }, { 4000, 3000 }, { 3000, 4000 }, { 4000, 200 }, { 90, 3000 }, { 20, 20 }, { 1, 1 }, { 1, 500 }, { 700, 3 } }
for _, s in ipairs(sizes) do
    local W, H = s[1], s[2]
    local at = frame.fit(W, H, { x = 0, y = 133, w = 1072, h = 1112 }, 56)
    if at.x < 56 or at.y < 133 + 56 or at.x + at.w > 1016 or at.y + at.h > 1189 then wrong("fit") end
    local kx, ky = at.w / W, at.h / H
    for _, ratio in ipairs({ 0, 1072 / 1448, 1 }) do for round = 1, 60 do
        local c = frame.new(W, H, kx, ky, 1)
        if ratio > 0 then c:shape(ratio) end
        for step = 1, 14 do
            local x0, y0, x1, y1 = c.x * kx, c.y * ky, (c.x + c.w) * kx, (c.y + c.h) * ky
            local b = { c.x, c.y, c.w, c.h }
            -- every handle and the inside can be taken, at its very place
            for sx = -1, 1 do for sy = -1, 1 do
                local a, d = c:part(sx < 0 and x0 or sx > 0 and x1 or (x0 + x1) / 2, sy < 0 and y0 or sy > 0 and y1 or (y0 + y1) / 2)
                if x1 - x0 > 3 and y1 - y0 > 3 and (a ~= sx or d ~= sy) then wrong("part") end
            end end
            if c:part(x1 + 69, y0) or c:part(x0, y0 - 69) then wrong("beside") end
            local px, py = x0 + (x1 - x0) * R(0, 2) / 2, y0 + (y1 - y0) * R(0, 2) / 2
            local sx, sy = c:part(px, py)
            local to = c:take(px, py)
            to(px, py)
            if (ratio == 0 or sx == 0 and sy == 0) and (c.x ~= b[1] or c.y ~= b[2] or c.w ~= b[3] or c.h ~= b[4]) then wrong("a touch alone moves it") end
            for n = 1, 3 do to(px + R(-1500, 1500) / n, py + R(-1500, 1500) / n) end
            if c.x < 0 or c.y < 0 or c.w < 1 or c.h < 1 or c.x + c.w > W or c.y + c.h > H then wrong("outside") end
            for _, v in ipairs({ c.x, c.y, c.w, c.h }) do if v %% 1 ~= 0 then wrong("not whole") end end
            if ratio == 0 then
                if c.w < c.least_w or c.h < c.least_h then wrong("too small") end
                if sx == 1 and c.x ~= b[1] or sx == -1 and c.x + c.w ~= b[1] + b[3] or sy == 1 and c.y ~= b[2] or sy == -1 and c.y + c.h ~= b[2] + b[4] then wrong("the other side moved") end
            elseif math.abs(c.w - c.h * ratio) > 1.01 + ratio and c.w > 1 and c.h > 1 then wrong("shape") end
            if ratio > 0 and sx ~= 0 and (sx == 1 and c.x ~= b[1] or sx == -1 and c.x + c.w ~= b[1] + b[3]) then wrong("the corner moved") end
            if sx == 0 and sy == 0 and (c.w ~= b[3] or c.h ~= b[4]) then wrong("moving changed the size") end
        end
        local b = { unpack(c.own) }
        for n = 1, 5 do c:shape(1); c:shape(1072 / 1448); c:shape(nil) end
        c:shape(1); local w = c.w; c:shape(1072 / 1448); c:shape(1); if c.w ~= w then wrong("switching shapes changes it") end
        for n = 1, 4 do if b[n] ~= c.own[n] then wrong("own") end end
        c:reset(); if not c:whole() or c.ratio then wrong("reset") end
    end end
end
local c = frame.new(1072, 1448, 1, 1, 1); c:shape(1072 / 1448); if not c:whole() then wrong("the screen's shape is the whole of a picture as large as the screen") end
c = frame.new(1000, 1000, 1, 1, 1); c:take(1000, 1000)(0, 0); if c.w ~= 136 or c.h ~= 136 then wrong("smallest " .. c.w) end
if c:part(68, 68) ~= 0 then wrong("inside of the smallest") end
c:take(68, 68)(5000, 5000); if c.x ~= 864 or c.y ~= 864 then wrong("to the corner") end
for what, n in pairs(bad) do io.write(what, ": ", n, "; ") end
io.write("done\n")
"""


def cut(path, box, whole, more=""):
    for f in ("out", "out.new"): os.path.exists(T + "/" + f) and os.remove(T + "/" + f)
    r = subprocess.run(["sh", "-c", more + 'exec "$@"', "sh", LUA, LIB + "/cut.lua", path, T + "/out"] + [str(int(v)) for v in (*box, *whole)], capture_output=True, timeout=60)
    return r.returncode


def near(a, b): return a.size == b.size and max(abs(x - y) for x, y in zip(a.convert("L").tobytes(), b.convert("L").tobytes())) <= 12


def colours(w, h):                              # soft, so that JPEG keeps it, and different everywhere
    im = Image.new("RGB", (w, h)); im.putdata([(x * 255 // w, y * 255 // h, (x + y) * 255 // (w + h)) for y in range(h) for x in range(w)]); return im


try:
    open(T + "/frame.lua", "w").write(FRAME % LIB)
    r = subprocess.run([LUA, T + "/frame.lua"], capture_output=True, text=True); ok("the frame, 25200 drags in ten sizes and three shapes: " + r.stdout.strip() + r.stderr[-300:], r.stdout == "done\n")

    im = colours(240, 160); box = (30, 20, 130, 110)
    for n in range(1, 9):                       # the camera's orientation: the frame counts as the picture is shown
        back = {1: None, 2: Image.FLIP_LEFT_RIGHT, 3: Image.ROTATE_180, 4: Image.FLIP_TOP_BOTTOM, 5: Image.TRANSPOSE, 6: Image.ROTATE_90, 7: Image.TRANSVERSE, 8: Image.ROTATE_270}[n]
        e = Image.Exif(); e[0x0112] = n; (im.transpose(back) if back is not None else im).save(T + "/p.jpg", exif=e, **JPEG)
        code = cut(T + "/p.jpg", (30, 20, 100, 90), (240, 160)); out = code == 0 and Image.open(T + "/out.new")
        ok("orientation %d: cut as it is shown, a JPEG that stands upright by itself" % n, out and out.format == "JPEG" and out.getexif().get(0x0112, 1) == 1 and near(out, im.crop(box)))
        open(T + "/o.lua", "w").write('package.path = "%s/?.lua"; print(require("photo").upright(io.open("%s/p.jpg", "rb"):read("*a")))' % (LIB, T))
        ok("   and its size is known before", subprocess.run([LUA, T + "/o.lua"], capture_output=True, text=True).stdout.split() == ["240", "160"])
    for name, mode in (("p.png", "RGB"), ("g.png", "L"), ("s.png", "RGBA"), ("p.gif", "P")):
        src = im.convert(mode)
        if mode == "RGBA": src.putalpha(Image.linear_gradient("L").resize(im.size))
        src.save(T + "/" + name); code = cut(T + "/" + name, (30, 20, 100, 90), (240, 160)); out = code == 0 and Image.open(T + "/out.new")
        ok("%s, %s: a PNG with exactly these pixels" % (name, mode), out and out.format == "PNG" and (out.convert("RGBA").tobytes() == Image.open(T + "/" + name).convert("RGBA").crop(box).tobytes()))
    for what, b in (("one pixel", (0, 0, 1, 1)), ("the upper left corner", (0, 0, 50, 40)), ("the lower right corner", (190, 120, 50, 40)), ("all of it", (0, 0, 240, 160))):
        code = cut(T + "/p.png", b, (240, 160)); ok(what, code == 0 and Image.open(T + "/out.new").convert("RGB").tobytes() == im.crop((b[0], b[1], b[0] + b[2], b[1] + b[3])).tobytes())
    ok("a frame that reaches outside is refused", [cut(T + "/p.png", b, (240, 160)) for b in ((-1, 0, 9, 9), (239, 0, 2, 9), (0, 159, 9, 2), (0, 0, 0, 9))] == [1] * 4)
    ok("a picture that has another size by now: 4", cut(T + "/p.png", box, (160, 240)) == 4)
    open(T + "/t.txt", "w").write("no picture"); ok("no picture: 2", cut(T + "/t.txt", box, (240, 160)) == 2)
    for name, n, want in (("p.jpg", 200, 2), ("p.png", 40, 1)):          # a picture whose end alone is missing is opened as far as it goes, as Rotate does
        data = open(T + "/" + name, "rb").read(); open(T + "/b", "wb").write(data[:n]); ok("%s, only its start: %d" % (name, want), cut(T + "/b", box, (240, 160)) == want)
    ok("gone: 1", cut(T + "/gone.png", box, (240, 160)) == 1)
    open(T + "/l.png", "wb").write(b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" + (4000).to_bytes(4, "big") * 2 + b"\x08\0\0\0\0" + b"\0" * 40); ok("too many pixels: 3", cut(T + "/l.png", box, (4000, 4000)) == 3)
    with open(T + "/h.png", "wb") as f: f.truncate(41 * 1048576)
    ok("too large a file: 3", cut(T + "/h.png", box, (240, 160)) == 3)
    Image.effect_noise((4200, 3000), 60).convert("RGB").save(T + "/big.jpg", quality=80)
    use = subprocess.run(["/usr/bin/env", "python3", "-c", "import resource, subprocess, sys; r = subprocess.run(sys.argv[1:]).returncode; print(r, resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss // 1024)",
                          LUA, LIB + "/cut.lua", T + "/big.jpg", T + "/out", "1", "1", "4198", "2998", "4200", "3000"], capture_output=True, text=True).stdout.split()
    ok("a photo of 12.6 million pixels, all but its edge: done, with %s MB at most" % use[1], use[0] == "0" and int(use[1]) < 220)
    bad = 0; random.seed(4)
    jpg = open(T + "/p.jpg", "rb").read()
    open(T + "/many.lua", "w").write('package.path = "%s/?.lua"; local p = require("photo"); for n = 1, 300 do local t = io.open("%s/d" .. n, "rb"):read("*a"); p.upright(t); p.taken(t) end print("done")' % (LIB, T))
    for n in range(1, 301):
        b = bytearray(jpg[:random.randrange(4, 400)] if n % 3 == 0 else jpg)
        for _ in range(random.randrange(1, 12)): b[random.randrange(2, min(len(b), 300))] = random.randrange(256)
        open(T + "/d%d" % n, "wb").write(bytes(b))
    r = subprocess.run([LUA, T + "/many.lua"], capture_output=True, text=True, timeout=30); ok("300 damaged photos: reading their start never fails " + r.stderr[-200:], r.stdout == "done\n")
finally:
    shutil.rmtree(T)
print("Failed: " + ", ".join(failed) if failed else "All passed")
sys.exit(bool(failed))
