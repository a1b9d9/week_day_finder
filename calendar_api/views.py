import logging
import time

from rest_framework import status
from rest_framework.request import Request
from rest_framework.response import Response
from rest_framework.views import APIView

from calendar_api.algorithm import find_matches
from calendar_api.cache import get_from_cache, save_to_cache
from calendar_api.logger import log_request
from calendar_api.models import RequestLog
from calendar_api.serializers import (
    LogInputSerializer,
    SearchInputSerializer,
    SearchOutputSerializer,
)
from calendar_api.utils import generate_query_key

logger = logging.getLogger(__name__)

from drf_spectacular.utils import extend_schema, OpenApiParameter
from drf_spectacular.types import OpenApiTypes

@extend_schema(
    parameters=[
        OpenApiParameter(
            name="day_of_month",
            type=OpenApiTypes.INT,
            location=OpenApiParameter.QUERY,
            required=True,
            description="Day of month, from 1 to 31",
        ),
        OpenApiParameter(
            name="day_of_week",
            type=OpenApiTypes.STR,
            location=OpenApiParameter.QUERY,
            required=True,
            description="Weekday name: Sunday, Monday, Tuesday, Wednesday, Thursday, Friday, Saturday",
        ),
        OpenApiParameter(
            name="year_start",
            type=OpenApiTypes.INT,
            location=OpenApiParameter.QUERY,
            required=True,
            description="Start year",
        ),
        OpenApiParameter(
            name="year_end",
            type=OpenApiTypes.INT,
            location=OpenApiParameter.QUERY,
            required=True,
            description="End year, must be greater than or equal to year_start",
        ),

    ],
    responses={200: SearchOutputSerializer},
    description="Find all month-year pairs where a given day of month falls on a given weekday within a year range.",
)
class SearchView(APIView):
    """
    GET /api/search/

    Full flow:
      1. Validate query parameters.
      2. Build a deterministic cache key.
      3. Check Redis — return immediately on cache hit.
      4. On cache miss, run the date-matching algorithm.
      5. Store the result in Redis for future requests.
      6. Log the request to PostgreSQL (best-effort).
      7. Return the structured JSON response.

    Error contract:
      400 — validation failure (bad input, range too large).
      503 — unexpected internal error (never exposes a stack trace).
    """

    def get(self, request: Request) -> Response:
        start_time = time.monotonic()

        # ── Step 1: Validate input ──────────────────────────────────────
        serializer = SearchInputSerializer(data=request.query_params)
        if not serializer.is_valid():
            return Response(
                serializer.errors,
                status=status.HTTP_400_BAD_REQUEST,
            )

        params = serializer.validated_data

        try:
            # ── Step 2: Build query key ─────────────────────────────────
            query_key = generate_query_key(
                day_of_week=params["day_of_week"],
                day_of_month=params["day_of_month"],
                year_start=params["year_start"],
                year_end=params["year_end"],
            )

            # ── Step 3: Check Redis cache ───────────────────────────────
            cached = get_from_cache(query_key)

            if cached is not None:
                response_ms = _elapsed_ms(start_time)
                log_request(
                    params=params,
                    result=cached["matches"],
                    source=RequestLog.SOURCE_CACHE,
                    response_ms=response_ms,
                )
                return _build_search_response(params, cached["matches"], RequestLog.SOURCE_CACHE)

            # ── Step 4: Run algorithm ───────────────────────────────────
            matches = find_matches(
                day_of_month=params["day_of_month"],
                day_of_week=params["day_of_week"],
                year_start=params["year_start"],
                year_end=params["year_end"],
            )

            # ── Step 5: Save to Redis ───────────────────────────────────
            cache_payload = {
                "matches": matches,
                "result_count": len(matches),
            }
            save_to_cache(query_key, cache_payload)

            # ── Step 6: Log to PostgreSQL ───────────────────────────────
            response_ms = _elapsed_ms(start_time)
            log_request(
                params=params,
                result=matches,
                source=RequestLog.SOURCE_COMPUTED,
                response_ms=response_ms,
            )

            # ── Step 7: Return result ───────────────────────────────────
            return _build_search_response(params, matches, RequestLog.SOURCE_COMPUTED)

        except Exception:
            logger.exception("Unexpected error in SearchView")
            return Response(
                {"error": "Service temporarily unavailable"},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )

from drf_spectacular.utils import extend_schema
@extend_schema(
    request=LogInputSerializer,
    responses={200: {"type": "object", "properties": {"status": {"type": "string"}}}},
    description="Log a request to PostgreSQL",
)
class LogView(APIView):
    """
    POST /api/log/

    Receives a full query + result payload from the mobile client and
    stores it in PostgreSQL with source="mobile_cache".

    No computation, no Redis — just logging.

    Error contract:
      400 — validation failure.
      500 — unexpected internal error (never exposes a stack trace).
    """

    def post(self, request: Request) -> Response:
        # ── Step 1: Validate input ──────────────────────────────────────
        serializer = LogInputSerializer(data=request.data)
        if not serializer.is_valid():
            return Response(
                serializer.errors,
                status=status.HTTP_400_BAD_REQUEST,
            )

        try:
            data = serializer.validated_data

            # ── Step 2: Log to PostgreSQL ───────────────────────────────
            log_request(
                params={
                    "day_of_month": data["day_of_month"],
                    "day_of_week": data["day_of_week"],
                    "year_start": data["year_start"],
                    "year_end": data["year_end"],
                },
                result=data["results"],
                source=data["source"],
                platform=data.get("platform"),
            )

            # ── Step 3: Return confirmation ─────────────────────────────
            return Response({"status": "ok"}, status=status.HTTP_200_OK)

        except Exception:
            logger.exception("Unexpected error in LogView")
            return Response(
                {"error": "Internal server error"},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR,
            )


# ---------------------------------------------------------------------------
# Private helpers — keep the view methods short and readable
# ---------------------------------------------------------------------------

def _elapsed_ms(start_time: float) -> int:
    """Return wall-clock milliseconds since *start_time* (monotonic)."""
    return int((time.monotonic() - start_time) * 1000)


def _build_search_response(
    params: dict,
    matches: list,
    source: str,
) -> Response:
    """
    Assemble and validate the search response through the output serializer.

    Using the serializer here ensures the response shape stays consistent
    even if the internal data structures evolve over time.
    """
    payload = {
        "query": {
            "day_of_month": params["day_of_month"],
            "day_of_week": params["day_of_week"],
            "year_start": params["year_start"],
            "year_end": params["year_end"],
        },
        "matches": matches,
        "result_count": len(matches),
        "source": source,
    }
    output = SearchOutputSerializer(payload)
    return Response(output.data, status=status.HTTP_200_OK)
