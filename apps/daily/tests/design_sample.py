"""The content of the approved design, as entries of the app. Used only by compare.py and its tests.
The other pages of the design get theirs when they are built."""

from sample import T


def _note(app_order, id, text, done=False, archived=False):
    return {"kind": "note", "id": id, "time": T + app_order, "content": {"text": text, "done": done, "archived": archived, "order": app_order * 1048576}}


NOTES = [
    _note(1, "d1", "Buy a stand for the Kindle. Check that it holds the cable without bending it"),
    _note(2, "d2", "Pay the phone bill", done=True),
    _note(3, "d3", "Renew the library card"),
    _note(4, "d4", "Call the electrician"),
    _note(5, "d5", "Send the July photos"),
    _note(6, "d6", "Return the drill", done=True),
    _note(7, "d7", "Ask about the window"),
]
ARCHIVED = [
    _note(8, "a1", "Pick up the parcel", done=True, archived=True),
    _note(9, "a2", "Measure the shelf for the bookends", archived=True),
    _note(10, "a3", "Water the plants on Friday", done=True, archived=True),
]
