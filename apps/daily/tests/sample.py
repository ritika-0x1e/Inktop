"""Invented data for the browser tests and the pictures. `app` is the page with the app's own functions."""

from datetime import date, timedelta

TODAY = "2026-12-27"
T = 1798300000000


def sample_entries(app):
    step = app.run("() => M.rules.ORDER_STEP")
    entries = []

    def add(kind, id, content):
        entries.append({"kind": kind, "id": id, "time": T + len(entries), "content": content})

    def note(id, text, **more):
        add("note", id, {"text": text, "done": False, "archived": False, "order": (len(entries) + 1) * step, **more})

    note("n1", "Water the plants on the balcony, and look whether the big pot needs new soil before the frost")
    note("n2", "Return the ladder", done=True)
    note("n3", "Renew the library card")
    note("n4", "Call the electrician")
    note("n5", "Sharpen the kitchen knives")
    note("n6", "Buy lamp oil", done=True)
    note("n7", "Mend the garden chair", archived=True)
    note("n8", "Sort the seed packets", archived=True, done=True)
    for i in range(1, 40):
        if i % 9 != 5 and i % 11 != 7:
            add("exercise", (date.fromisoformat(TODAY) - timedelta(i)).isoformat(), {"done": True})
    add("event-type", "market", {"name": "Market", "symbol": "star", "hideOnLock": True, "order": 9 * step})
    add("event", "e1", {"name": "Alex", "type": "birthday", "date": "2020-12-12", "repeat": "year"})
    add("event", "e2", {"name": "Rent", "type": "bill-due", "date": "2026-08-31", "repeat": "month"})
    add("event", "e3", {"name": "Winter break", "type": "holiday", "date": "2026-12-24", "repeat": "never"})
    add("event", "e4", {"name": "", "type": "holiday", "date": "2026-12-25", "repeat": "year"})
    add("event", "e5", {"name": "Dentist", "type": "appointment", "date": "2026-12-04", "repeat": "never"})
    add("event", "e6", {"name": "Water", "type": "bill-due", "date": "2026-12-04", "repeat": "never"})
    add("event", "e7", {"name": "", "type": "market", "date": "2026-12-04", "repeat": "never"})
    return entries


def sample_backup(app, entries=None, damaged=()):
    """Written by the app's own code."""
    return app.run("(time, entries, damaged) => M.data.writeFile({ writer: 'backup', time, entries, damaged })",
                   T, sample_entries(app) if entries is None else entries, list(damaged))
