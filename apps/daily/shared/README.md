# Daily: shared parts

Read by the phone app now and by the Kindle's side later. The JavaScript files are pure functions; the JSON files hold everything a second language needs.

| File | What |
| --- | --- |
| `data.js` | Reading, writing and merging the data files |
| `rules.js` | Dates, streaks, repeats, marks, order of notes |
| `layout.js`, `layout.json` | The dashboard's grid: rules, sizes of each widget, start layout, the check for a damaged one |
| `view.js` | From entries to what the pages show; the settings file |
| `symbols.json` | The ten event symbols. Sizes and greys are those of the [design](../design/README.md) |
| `config.example.json` | Neutral example settings, also what a new user starts with. A real `config.json` is never in git |
| `samples/` | Input with the expected output. Any other implementation must give the same |

## Data file, version 1
UTF-8 text, one JSON object per line, lines end with `\n`. Each writer has its own file: `phone.txt`, `kindle.txt`. A backup is the same format.

    {"format":"inktop-daily","version":1,"writer":"phone"}
    {"kind":"note","id":"a1","time":1798346096789,"content":{"text":"Water the plants","done":false,"archived":false,"order":1048576}}
    {"kind":"note","id":"a2","time":1798346100000,"deleted":true}

- First line: the format and its version. A higher version than you know: do not read, change or overwrite the file, and say so. No such first line: not our file, leave it alone.
- `kind`: small letters and `-`. `id`: text of 1 to 200 UTF-16 units. `time`: milliseconds since 1970, 0 to 8640000000000000.
- Either `content` (an object) or `"deleted":true`, never both.
- Numbers are whole and between -(2^53-1) and 2^53-1. Text has no half surrogates. At most 12 levels deep.
- Empty lines are skipped. Any other line that breaks a rule is **damaged**: kept word for word at the end of the file, and reported.
- Entries of an unknown kind, and fields you do not know, are kept.

### Merging
For each kind and id:
1. The higher `time` wins.
2. Equal times: an entry with content wins over a delete mark.
3. Still equal: write both as JSON with sorted keys and no spaces, with non-ASCII characters as they are; the one that is greater, byte by byte in UTF-8, wins.

So the order of reading never matters. Delete marks stay for good. Damaged lines of both files are kept, each once.
A new change gets the present time, or the entry's newest known time plus 1 if that is not later.
Lists stay lists: an empty list must not turn into an empty object.

### Kinds
| Kind | Id | Content |
| --- | --- | --- |
| `note` | random | `text`, `done`, `archived`, `order` |
| `exercise` | the date | `done` |
| `exercise-reset` | the date | empty: the streak counts from this day |
| `event` | random | `name` (may be empty), `type`, `date`, `repeat`: `never`, `month`, `year`, and `end` for more than one day, see below |
| `event-type` | random, or the example's | `name`, `symbol`, `order`. Build 1 also wrote `hideOnLock`; ignore it |
| `widget` | `leetcode`, `exercise`, `reading`, `calendar`, `expenses`, `notes`, `weather` | `use`, and `lock`: on the lock screen. Without `lock` it is on, but off for `expenses` and `weather` |
| `setting` | `week-start`, `theme`, `leetcode-user` | `value`. `theme` is only the phone's. The user name has 1 to 60 letters, digits, `_` and `-`; without one there is no such entry |
| `layout` | `draft` | `items`, `off`, `weather`: the phone's draft of the dashboard. Do not show a draft |

The example settings count as entries with time 0, so every real change wins over them. They are not written to a file.

### Events over several days
- `end` is the last day, a date later than `date`. If it is missing, damaged or not later, the event has one day; the entry is kept as it is.
- Every day from the first to the last has the mark. A month's list has each time that touches the month once, also one that began before it.
- Repeating moves the first day by the usual rule and keeps the number of days: at most 28 for `month` and 365 for `year`. What is longer counts as that many.
- An event whose type is gone has the empty dot, also on the lock screen.
- A month is shown with at least five weeks, filled up with the days beside it.

### Settings file
`config.example.json` shows the format: `weekStart`, `theme`, `widgets`, `lockScreen`, `eventTypes`, and `leetcodeUser` when there is one. Any part may be missing. Nothing in it may be wrong, or none of it is used.

Dates are calendar days as text, `2026-12-27`, never moments. Orders are whole numbers, smaller first; the id decides between equal ones.
