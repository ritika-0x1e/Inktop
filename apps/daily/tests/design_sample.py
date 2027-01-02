"""The content of the approved design, as entries of the app. Used only by compare.py and its tests."""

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


def _event(place, id, type, date, repeat="never", name="", **more):
    return {"kind": "event", "id": id, "time": T + place, "content": {"name": name, "type": type, "date": date, "repeat": repeat, **more}}


# The drawing also has a square on the 31st, without an event for it in its list or its counts. It is not here.
EVENTS = [
    _event(11, "v1", "bill-due", "2026-12-04", "month"),
    _event(12, "v2", "birthday", "2026-12-12", "year"),
    _event(13, "v3", "appointment", "2026-12-16", name="Dentist"),
    _event(14, "v4", "trip", "2026-12-19", end="2026-12-20"),
    _event(15, "v5", "holiday", "2026-12-25", "year"),
    _event(16, "v6", "birthday", "2026-12-27", "year"),
]
# The nine days at the start of November are the best streak, before the 30 days that are shown.
_DAYS = {"2026-11": [1, 2, 3, 4, 5, 6, 7, 8, 9, 28, 29], "2026-12": [1, 2, 4, 7, 8, 10, 11, 12, 13, 15, 16, 17, 19, 20, 22, 24, 25, 26, 27]}
EXERCISE = [{"kind": "exercise", "id": f"{month}-{day:02}", "time": T + 20, "content": {"done": True}} for month, days in _DAYS.items() for day in days]
ALL = NOTES + EVENTS + EXERCISE
