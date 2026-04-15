from django.conf import settings
from rest_framework import serializers

from calendar_api.models import RequestLog
from calendar_api.utils import normalize_weekday
from calendar_api.validators import VALID_WEEKDAYS


# ---------------------------------------------------------------------------
# Input serializers — validate incoming request data
# ---------------------------------------------------------------------------

class SearchInputSerializer(serializers.Serializer):
    """
    Validates GET query parameters for the /api/search/ endpoint.

    All four fields are required.  Additional cross-field rules (year ordering,
    range cap) are enforced in the validate() method so that single-field
    errors surface first.
    """

    day_of_month = serializers.IntegerField(min_value=1, max_value=31)
    day_of_week = serializers.CharField(max_length=10)
    year_start = serializers.IntegerField()
    year_end = serializers.IntegerField()

    def validate_day_of_week(self, value: str) -> str:
        normalized = normalize_weekday(value)
        if normalized not in VALID_WEEKDAYS:
            raise serializers.ValidationError(
                f"day_of_week must be one of: {', '.join(sorted(VALID_WEEKDAYS))}"
            )
        # Store the title-cased form for clean display in the response,
        # while downstream code normalizes again when building cache keys.
        return normalized.capitalize()

    def validate(self, attrs: dict) -> dict:
        year_start = attrs["year_start"]
        year_end = attrs["year_end"]

        if year_start > year_end:
            raise serializers.ValidationError(
                {"error": "year_start must be less than or equal to year_end"}
            )

        max_range = getattr(settings, "MAX_YEAR_RANGE", 200)
        if (year_end - year_start) > max_range:
            raise serializers.ValidationError(
                {"error": f"Year range cannot exceed {max_range} years"}
            )

        return attrs


class LogInputSerializer(serializers.Serializer):
    """
    Validates the POST body for the /api/log/ endpoint.

    The mobile client sends the full query parameters plus the pre-computed
    results so we can log them without re-running the algorithm.
    """

    day_of_month = serializers.IntegerField(min_value=1, max_value=31)
    day_of_week = serializers.CharField(max_length=10)
    year_start = serializers.IntegerField()
    year_end = serializers.IntegerField()
    results = serializers.ListField(child=serializers.DictField())
    result_count = serializers.IntegerField(min_value=0)
    source = serializers.ChoiceField(
        choices=[c[0] for c in RequestLog.SOURCE_CHOICES],
    )
    platform = serializers.CharField(max_length=20, required=False, default=None)

    def validate_day_of_week(self, value: str) -> str:
        normalized = normalize_weekday(value)
        if normalized not in VALID_WEEKDAYS:
            raise serializers.ValidationError(
                f"day_of_week must be one of: {', '.join(sorted(VALID_WEEKDAYS))}"
            )
        return normalized.capitalize()


# ---------------------------------------------------------------------------
# Output serializers — shape outgoing response data
# ---------------------------------------------------------------------------

class MatchSerializer(serializers.Serializer):
    """Formats a single month-year match in the search response."""

    year = serializers.IntegerField()
    month = serializers.IntegerField()
    label = serializers.CharField()


class SearchOutputSerializer(serializers.Serializer):
    """
    Formats the full response for GET /api/search/.

    Nested structure:
      {
        "query":        { ... original params ... },
        "matches":      [ { year, month, label }, ... ],
        "result_count": int,
        "source":       "computed" | "cache"
      }
    """

    query = serializers.DictField()
    matches = MatchSerializer(many=True)
    result_count = serializers.IntegerField()
    source = serializers.CharField()
