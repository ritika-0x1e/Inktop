# Samples

Invented data. Every implementation of the shared rules must give the expected output.

- `merge/phone.txt` and `merge/kindle.txt`, merged in either order, give `merge/expected.txt` (written with the writer `merged`).
- `rules.json`: a function of `rules.js`, its input and its output.
- `layout.json`: steps on the start layout and the places after them, as `[widget, x, y, w, h]`.
- `build-1/`: a backup and a settings file written by the code of build 1. They must open unchanged, with `hideOnLock` ignored.
