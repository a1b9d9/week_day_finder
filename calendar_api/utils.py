import hashlib
from datetime import date


def normalize_weekday(day_of_week: str) -> str:
    """
    Return a lowercase, whitespace-stripped weekday name.

    Every other helper in this module expects a normalized weekday so that
    cache keys are deterministic regardless of how the client formats the
    input (e.g. "Sunday", " SUNDAY ", "sunday" all become "sunday").
    """
    return day_of_week.strip().lower()


def generate_query_key(
    day_of_week: str,
    day_of_month: int,
    year_start: int,
    year_end: int,
) -> str:
    """
    Build the canonical cache key for a search query.

    Format: {day_of_week_lowercase}|{day_of_month}|{year_start}|{year_end}
    Example: "sunday|15|2020|2025"

    The pipe-separated format is chosen because:
      - It is human-readable in Redis CLI / monitoring tools.
      - None of the individual components can contain a pipe, so the key
        is unambiguously reversible.
      - It stays short enough to be used directly as a Redis key.
    """
    return f"{normalize_weekday(day_of_week)}|{day_of_month}|{year_start}|{year_end}"


def generate_query_hash(query_key: str) -> str:
    """
    Return the SHA-256 hex digest of *query_key*.

    Stored in RequestLog.query_hash so that the database can look up
    previous logs for the same query with a single indexed column instead
    of a composite filter across four fields.
    """
    return hashlib.sha256(query_key.encode("utf-8")).hexdigest()


def format_month_label(year: int, month: int) -> str:
    """
    Return a short human-friendly label like "Mar-2020".

    Uses date(year, month, 1) to get the abbreviated month name via
    strftime.  The day is always 1 because we only need the month name;
    day=1 is valid for every month so no ValueError is possible here.
    """
    return f"{date(year, month, 1).strftime('%b')}-{year}"
