"""
Core date-matching algorithm for the calendar query system.

Time complexity
───────────────
O(Y × 12) where Y = year_end − year_start + 1.

For every year in the range we check all 12 months — a constant factor —
so the algorithm scales linearly with the number of years.  Even a 200-year
range only evaluates 2 400 iterations, which completes in under a
millisecond on modern hardware.

Leap years and short months
───────────────────────────
Not every (year, month, day_of_month) triple is a valid calendar date.
For example:
  • Feb 30 never exists.
  • Feb 29 exists only in leap years.
  • Apr 31, Jun 31, Sep 31, Nov 31 never exist.

Rather than maintaining a separate lookup table of month lengths (which
would also need leap-year logic), we rely on the stdlib datetime
constructor: it raises ValueError for any invalid date.  The try/except
in the inner loop catches that and simply skips the month — no special
cases, no duplicated calendar math.

Scalability note
────────────────
This function is pure computation with no I/O.  It can be called from
multiple stateless API instances concurrently.  If profiling ever shows
it is a bottleneck (unlikely), it could be offloaded to a Celery worker
without changing its signature.
"""

from datetime import datetime
from typing import TypedDict

from calendar_api.utils import format_month_label, normalize_weekday


class Match(TypedDict):
    year: int
    month: int
    label: str


def find_matches(
    day_of_month: int,
    day_of_week: str,
    year_start: int,
    year_end: int,
) -> list[Match]:
    """
    Return every (year, month) where *day_of_month* falls on *day_of_week*.

    Parameters
    ----------
    day_of_month : int
        The calendar day to test (1–31).
    day_of_week : str
        English weekday name, any casing (e.g. "Sunday", "FRIDAY").
    year_start : int
        First year of the range (inclusive).
    year_end : int
        Last year of the range (inclusive).

    Returns
    -------
    list[Match]
        Each element is {"year": int, "month": int, "label": str}.
        Results are ordered chronologically (earliest first).
    """
    target_weekday = normalize_weekday(day_of_week)
    matches: list[Match] = []

    for year in range(year_start, year_end + 1):
        for month in range(1, 13):
            try:
                # datetime() raises ValueError when the date does not exist,
                # e.g. datetime(2023, 2, 30) or datetime(2023, 4, 31).
                # This is the simplest and most reliable way to handle
                # variable month lengths and leap years without reimplementing
                # calendar arithmetic.
                date = datetime(year, month, day_of_month)
            except ValueError:
                # Month does not have this many days — skip safely.
                continue

            # strftime("%A") returns the full English weekday name ("Sunday").
            if date.strftime("%A").lower() == target_weekday:
                matches.append(
                    Match(
                        year=year,
                        month=month,
                        label=format_month_label(year, month),
                    )
                )

    return matches
