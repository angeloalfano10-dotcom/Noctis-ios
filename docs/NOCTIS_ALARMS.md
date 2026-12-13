# Alarms from the phone: what NOCTIS has to accept

The app sets NOCTIS's alarms and, while it tracks a night, tells NOCTIS when a light moment comes inside an alarm's wake
window. **The phone never rings.** NOCTIS keeps the alarms and rings them, with or without the phone.

The NOCTIS software in the handoff (`server/noctis_bridge.py`) doesn't know any of this yet. Until it does, the app shows
"This NOCTIS can't take alarms from the phone yet" and offers nothing it can't do. To turn it on, NOCTIS (or the cloud
service that stands in for the bridge) needs the three things below. They travel over the same sealed channel as every
other request, in the same shape (`{"id", "op", "args"}` in, `{"re", "ok", ...}` back).

## 1. Say that alarms can be set: `alarms` in the state

Add the list to the state that `hello`, `settings`, `contacts` and the others already return:

```json
"alarms": [
  {"id": "a1", "time": "06:45", "days": [1, 2, 3, 4, 5], "window": 30, "on": true},
  {"id": "a2", "time": "09:00", "days": [6, 7], "window": 0, "on": false}
]
```

- `id`: any short string, made by the phone for a new alarm. Keep it as it is.
- `time`: 24-hour `HH:MM`, in NOCTIS's own time zone (the one in `now`).
- `days`: 1 is Monday, 7 is Sunday. An empty list means once, at the next `time`, and then the alarm turns itself off.
- `window`: minutes before `time` in which NOCTIS may ring early (0, 10, 20, 30 or 45). 0 means exactly at `time`.
- `on`: whether it rings.

An empty list (`"alarms": []`) means "I can take alarms, and there are none". **Leaving the key out** means "I can't take
alarms from the phone", which is how the app tells an old NOCTIS from a new one.

Alarms made on NOCTIS itself (on its face, or by voice) belong in this list too, so the phone shows them.

## 2. `alarms`: replace the list

```json
{"id": "…", "op": "alarms", "args": {"list": [ …up to 8 alarms as above… ]}}
```

Replace every alarm with the list, keep it through a restart, and answer with the new state:
`{"re": "…", "ok": true, "state": { …, "alarms": [ … ] }}`. The app shows what comes back, so if NOCTIS drops or
changes an alarm, say so by sending back what it really keeps.

## 3. `wake`: a light moment, now

```json
{"id": "…", "op": "wake", "args": {"id": "a1", "why": "light"}}
```

Sent at most once per alarm per morning, only inside the alarm's window, when the phone hears the stirring of light sleep.
If alarm `a1` is on and its window is open right now, ring it now, exactly as if its time had come (and don't ring it again
at `time`). Otherwise do nothing. Answer `{"re": "…", "ok": true}` either way, quickly: the phone gives up after 12
seconds and tries again at the next light moment.

If the phone never sends `wake` (it wasn't tracking, or no light moment came), NOCTIS rings at `time` as it always would.

## Tested in the app

`Packages/NoctisCore/Tests/NoctisCoreTests/SleepSessionTests.swift` runs these against a stand-in NOCTIS that does exactly
this (`FakeNoctis` in `Fakes.swift`), and checks that an old NOCTIS without `alarms` is told apart.
