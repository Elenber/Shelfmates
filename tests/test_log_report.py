import io
import json
import tempfile
import unittest
from contextlib import redirect_stdout
from datetime import datetime
from pathlib import Path

from tools.log_report import report


def event(day, name, hour=12, minute=0, **data):
    stamp = datetime(2026, 1, day, hour, minute).timestamp()
    return dict(data, event=name, t=stamp)


class ReportTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.base = [event(1, "session_start", install="abc"), event(1, "capsule_opened"),
                     event(1, "session_end", 12, 1)]

    def log(self, name, rows):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("\n".join(map(json.dumps, rows)), encoding="utf-8")
        return path

    def summary(self, *paths):
        output = io.StringIO()
        with redirect_stdout(output):
            report(paths)
        return output.getvalue()

    def test_snapshots(self):
        early = self.base + [event(2, "active")]
        a = self.log("2026-01-02/events.jsonl", early)
        b = self.log("2026-01-07/events.jsonl", early + [event(7, "guest_served")])
        result = self.summary(b, a)
        self.assertEqual(result.count(" | запуск "), 1)
        self.assertIn(f"{b}, {a}", result)
        self.assertIn("Д2 да | Д7 да", result)
        self.assertIn("капсулы 1 |", result)
        self.assertIn("Д7 нет данных", self.summary(a))

    def test_receipt_and_denominator(self):
        late = self.log("2026-01-08.jsonl", self.base)
        early = self.log("2026-01-02.jsonl", self.base)
        other = self.log("2026-01-07.jsonl", [event(1, "session_start", install="xyz")])
        result = self.summary(late, early, other)
        self.assertIn("Д7 нет |", result)
        self.assertIn("7-й день — 0/1 (0.0%) | нет данных: 1", result)

    def test_midnight(self):
        rows = [event(1, "session_start", 23, 57), event(1, "active", 23, 58), event(2, "active", 0, 3)]
        self.assertIn("дни игры 1, 2 | Д2 да", self.summary(self.log("log", rows)))

    def test_folder_only(self):
        rows = self.base + [event(2, "session_start"), event(2, "active"),
                            event(2, "log_folder_opened", 12, 1), event(3, "session_start")]
        self.assertIn("дни игры 1 | Д2 нет |", self.summary(self.log("log", rows)))

    def test_legacy_sessions(self):
        rows = [event(1, "session_start", 23, 51), event(2, "session_end", 0, 10)]
        result = self.summary(self.log("a", rows), self.log("b", rows))
        self.assertEqual(result.count("дни игры 2 | Д2 да"), 2)

    def test_unclosed_session_and_first_install(self):
        rows = self.base + [event(2, "session_start", install="other"), event(2, "offline_return", 12, 10),
                            event(7, "session_start"), event(7, "offline_return", 12, 9)]
        result = self.summary(self.log("2026-01-07/2026-01-08.jsonl", rows), self.log("early", self.base))
        self.assertEqual(result.count(" | запуск "), 1)
        self.assertIn("дни игры 1, 2 | Д2 да | Д7 нет данных", result)

    def test_folder_at_five_minutes(self):
        rows = self.base + [event(2, "session_start"), event(2, "active"), event(2, "log_folder_opened", 12, 5)]
        self.assertIn("Д2 да", self.summary(self.log("log", rows)))
