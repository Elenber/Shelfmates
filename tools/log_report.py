"""Сводка по установкам. Календарные дни считаются по местному времени."""

import argparse
import json
import re
from collections import Counter
from datetime import date, datetime, time, timedelta
from pathlib import Path


PASSIVE = {"session_start", "session_end", "offline_return", "log_folder_opened"}


def received_on(path):
    pattern = re.compile(r"(?<!\d)\d{4}-\d{2}-\d{2}(?!\d)")
    for i, part in enumerate(path.parts):
        match = pattern.search(part) if i == len(path.parts) - 1 else pattern.fullmatch(part)
        if match:
            try:
                return date.fromisoformat(match.group())
            except ValueError:
                continue
    return date.min


def read_log(path):
    install = None
    rows = {}
    with path.open(encoding="utf-8-sig", errors="replace") as log:
        for line in log:
            try:
                row = json.loads(line)
                event = row["event"]
                stamp = row["t"]
                if not isinstance(event, str) or type(stamp) not in (int, float):
                    continue
                datetime.fromtimestamp(stamp)
            except (ValueError, TypeError, KeyError, OverflowError, OSError, RecursionError):
                continue
            if not install and isinstance(row.get("install"), str):
                install = row["install"]
            # Identical lines can come from one frame, so count them instead of dropping repeats.
            key = json.dumps(row, sort_keys=True)
            rows[key] = [row, rows[key][1] + 1] if key in rows else [row, 1]
    return install, rows


def sessions(rows):
    current = []
    for row in rows:
        if row["event"] == "session_start" and current:
            yield current
            current = []
        current.append(row)
        if row["event"] == "session_end":
            yield current
            current = []
    if current:
        yield current


def local_day(row):
    return datetime.fromtimestamp(row["t"]).date()


def play_days(rows):
    active = set()
    for session in sessions(rows):
        start, end = session[0]["t"], session[-1]["t"]
        started = session[0]["event"] == "session_start"
        if started and end - start < 300 and any(r["event"] == "log_folder_opened" for r in session):
            continue
        active.update(local_day(r) for r in session if r["event"] not in PASSIVE)
        if not started or end - start < 600:
            continue
        day, last = local_day(session[0]), local_day(session[-1])
        while day < last:
            tomorrow = day + timedelta(days=1)
            midnight = datetime.combine(tomorrow, time.min).timestamp()
            if midnight - start >= 600:
                active.add(day)
            day, start = tomorrow, midnight
        if end - start >= 600:
            active.add(day)
    return active


def report(paths):
    players = {}
    for path in paths:
        install, rows = read_log(path)
        files, events = players.setdefault(install or path, ([], {}))
        files.append(path)
        # The week log of a tester extends the day-2 one: keep each line as often as the fullest file has it.
        for key, (row, count) in rows.items():
            if key not in events or events[key][1] < count:
                events[key] = [row, count]

    eligible = Counter()
    returned = Counter()
    for files, events in players.values():
        rows = sorted((row for row, count in events.values() for _ in range(count)), key=lambda row: row["t"])
        first = next((local_day(r) for r in rows if r["event"] == "session_start"), None)
        latest = max(map(received_on, files))
        if rows:
            latest = max(latest, local_day(rows[-1]))
        active = play_days(rows)
        counts = Counter(r["event"] for r in rows)
        steps = {}
        for row in rows:
            if row["event"] == "tutorial_step":
                if isinstance(row.get("id"), str) and isinstance(row.get("skipped"), bool):
                    steps.setdefault(row["id"], row["skipped"])
        days = sorted((day - first).days + 1 for day in active if first and day >= first)
        visits = []
        for number in (2, 7):
            status = "нет данных"
            if first and (number in days or (latest - first).days >= number):
                eligible[number] += 1
                returned[number] += number in days
                status = "да" if number in days else "нет"
            visits.append(f"Д{number} {status}")
        played = ", ".join(map(str, days if first else sorted(active))) or "—"
        done = ", ".join(key for key in steps if not steps[key]) or "—"
        skipped = ", ".join(key for key in steps if steps[key]) or "—"
        print(f"{', '.join(map(str, files))} | запуск {first or '—'} | дни игры {played} | {' | '.join(visits)}"
              f" | пройдены {done} | пропущены {skipped}"
              f" | смены состава {counts['team_changed']} | гости {counts['guest_served']}"
              f" | капсулы {counts['capsule_opened']} | куплено капсул {counts['capsule_bought']}")
    for number in (2, 7):
        total = eligible[number]
        count = returned[number]
        share = f"{count}/{total} ({count / total:.1%})" if total else "нет данных"
        print(f"Вернулись на {number}-й день — {share} | нет данных: {len(players) - total}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("paths", nargs="+", type=Path, help="файлы events.jsonl или папки")
    args = parser.parse_args()
    files = {}
    for path in args.paths:
        if path.is_dir():
            for log in sorted(path.rglob("events.jsonl")):
                if log.is_file():
                    files.setdefault(log.resolve(), log)
        elif path.is_file():
            files.setdefault(path.resolve(), path)
        else:
            parser.error(f"Не найден файл или папка {path}")
    if not files:
        parser.error("Журналы events.jsonl не найдены")
    report(files.values())


if __name__ == "__main__":
    main()
