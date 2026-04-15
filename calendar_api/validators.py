from django.conf import settings
from rest_framework.exceptions import ValidationError

from calendar_api.utils import normalize_weekday

VALID_WEEKDAYS = {
    "sunday",
    "monday",
    "tuesday",
    "wednesday",
    "thursday",
    "friday",
    "saturday",
}


def validate_day_of_month(value: int) -> None:
    """Raise ValidationError if day_of_month is outside 1–31."""
    if not 1 <= value <= 31:
        raise ValidationError({"error": "day_of_month must be between 1 and 31"})


def validate_day_of_week(value: str) -> None:
    """Raise ValidationError if the weekday name is not one of the seven valid days."""
    if normalize_weekday(value) not in VALID_WEEKDAYS:
        raise ValidationError(
            {"error": f"day_of_week must be one of: {', '.join(sorted(VALID_WEEKDAYS))}"}
        )


def validate_year_range(year_start: int, year_end: int) -> None:
    """Raise ValidationError if year_start is greater than year_end."""
    if year_start > year_end:
        raise ValidationError({"error": "year_start must be less than or equal to year_end"})


def validate_range_size(year_start: int, year_end: int) -> None:
    """
    Raise ValidationError if the span exceeds MAX_YEAR_RANGE.

    MAX_YEAR_RANGE is read from Django settings so it can be tuned per
    environment without touching code.
    """
    max_range = getattr(settings, "MAX_YEAR_RANGE", 200)
    if (year_end - year_start) > max_range:
        raise ValidationError(
            {"error": f"Year range cannot exceed {max_range} years"}
        )


def validate_all(params: dict) -> None:
    """
    Run every validation rule in order and raise on the first failure.

    Designed to be called once from the view before any Redis / DB work.
    Accepts a dict with keys: day_of_month, day_of_week, year_start, year_end.
    """
    validate_day_of_month(params["day_of_month"])
    validate_day_of_week(params["day_of_week"])
    validate_year_range(params["year_start"], params["year_end"])
    validate_range_size(params["year_start"], params["year_end"])
