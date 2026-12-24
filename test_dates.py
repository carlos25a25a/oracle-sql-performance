"""Check calendar-day semantics using SQLite and ISO timestamps, independently of Oracle."""

import sqlite3
import unittest
from datetime import datetime, timedelta

DAY = "2024-02-29"
START = "2024-02-29 00:00:00"
STOP = "2024-03-01 00:00:00"
INTERVAL = "posted_at >= ? and posted_at < ?"


def events():
    base = datetime(2024, 1, 1)
    for minute in range(90 * 1440):
        instant = base + timedelta(minutes=minute)
        yield minute + 1, instant.isoformat(" "), 1 + minute % 11
    yield -1, "2024-02-28 23:59:59", 1
    yield -2, START, 2
    yield -3, "2024-02-29 23:59:59", 3
    yield -4, STOP, 4
    yield -5, None, 5


class CalendarDayTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.db = sqlite3.connect(":memory:")
        cls.addClassCleanup(cls.db.close)
        cls.db.execute("create table events (id integer primary key, posted_at text, units integer)")
        cls.db.executemany("insert into events values (?, ?, ?)", events())
        cls.db.execute("create index by_time on events (posted_at)")

    def ids(self, predicate, *values):
        query = "select id from events where " + predicate
        return {row[0] for row in self.db.execute(query, values)}

    def test_same_ids_and_calendar_day(self):
        by_date = self.ids("date(posted_at) = ?", DAY)
        by_range = self.ids(INTERVAL, START, STOP)
        # 59 complete days from Jan 1 to Feb 29. Positive IDs start at 1.
        expected = set(range(59 * 1440 + 1, 60 * 1440 + 1)) | {-2, -3}
        self.assertEqual(by_date, expected)
        self.assertEqual(by_range, expected)

    def test_aggregate(self):
        query = "select count(*), sum(units) from events where " + INTERVAL
        self.assertEqual(self.db.execute(query, (START, STOP)).fetchone(), (1442, 8644))

    def test_inclusive_upper_bound_counts_two_more(self):
        inclusive = self.ids("posted_at between ? and ?", START, STOP)
        correct = self.ids(INTERVAL, START, STOP)
        self.assertEqual(inclusive - correct, {-4, 86401})

    def test_adjacent_days_and_missing_time(self):
        today = self.ids(INTERVAL, START, STOP)
        tomorrow = self.ids(INTERVAL, STOP, "2024-03-02 00:00:00")
        self.assertTrue(today.isdisjoint(tomorrow))
        self.assertIn(-4, tomorrow)
        self.assertNotIn(-5, today | tomorrow)


if __name__ == "__main__":
    unittest.main()
