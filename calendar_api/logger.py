"""
Best-effort request logger for the calendar query system.

Design principle — logging must never affect correctness
────────────────────────────────────────────────────────
Request logs are an analytics/auditing concern.  The user cares about
getting the correct search result — not about whether we recorded it in
PostgreSQL.  Therefore:

  • log_request() catches all exceptions.
  • If PostgreSQL is unreachable, the payload is pushed onto a Redis
    retry queue ("failed_logs_queue") so it can be replayed later by
    the retry_failed_logs management command.
  • If *both* PostgreSQL and Redis are down, the log entry is lost but
    the API response is still returned to the client.
  • No function in this module ever raises an exception to its caller.

Retry queue
───────────
The Redis list "failed_logs_queue" acts as a simple FIFO buffer.
Entries are JSON-encoded dicts containing the full set of model fields,
so replay is self-contained and does not require the original request.
The management command (TASK 10) pops entries and writes them to
PostgreSQL.
"""

import json
import logging

import redis as raw_redis
from django.conf import settings

from calendar_api.models import RequestLog
from calendar_api.utils import generate_query_hash, generate_query_key

logger = logging.getLogger(__name__)

FAILED_LOGS_QUEUE = "failed_logs_queue"


def _build_log_payload(
    params: dict,
    result: list,
    source: str,
    response_ms: int | None,
    platform: str | None,
) -> dict:
    """
    Assemble the full dict of fields needed to create a RequestLog row.

    Centralised here so that both the primary write path and the retry
    queue use an identical payload shape.
    """
    query_key = generate_query_key(
        day_of_week=params["day_of_week"],
        day_of_month=params["day_of_month"],
        year_start=params["year_start"],
        year_end=params["year_end"],
    )
    return {
        "query_hash": generate_query_hash(query_key),
        "day_of_month": params["day_of_month"],
        "day_of_week": params["day_of_week"],
        "year_start": params["year_start"],
        "year_end": params["year_end"],
        "result_count": len(result),
        "results": result,
        "source": source,
        "platform": platform,
        "response_ms": response_ms,
    }


def _write_log_to_db(payload: dict) -> None:
    """Create a RequestLog row from a payload dict.  May raise on DB failure."""
    RequestLog.objects.create(**payload)


def _push_to_retry_queue(payload: dict) -> None:
    """
    Push a failed log payload onto the Redis retry list.

    Uses a raw redis-py client (not Django cache) because the retry queue
    is a list (RPUSH/LPOP), which the Django cache API does not expose.
    If Redis is also unreachable, the entry is lost — we log an error
    but still never raise.
    """
    try:
        redis_url = getattr(settings, "CACHES", {}).get(
            "default", {},
        ).get("LOCATION", "redis://localhost:6379/0")
        client = raw_redis.Redis.from_url(redis_url)
        client.rpush(FAILED_LOGS_QUEUE, json.dumps(payload))
        logger.info("Queued failed log to Redis retry list.")
    except Exception:
        logger.error(
            "Could not push failed log to Redis retry queue — entry is lost.",
            exc_info=True,
        )


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

def log_request(
    params: dict,
    result: list,
    source: str,
    response_ms: int | None = None,
    platform: str | None = None,
) -> None:
    """
    Record a request log to PostgreSQL (best-effort).

    On DB failure the payload is pushed to the Redis retry queue.
    On total failure (DB + Redis both down) the entry is silently
    dropped — the API response is never affected.
    """
    payload = _build_log_payload(params, result, source, response_ms, platform)

    try:
        _write_log_to_db(payload)
    except Exception:
        logger.warning(
            "PostgreSQL log write failed — pushing to retry queue.",
            exc_info=True,
        )
        _push_to_retry_queue(payload)


def retry_failed_logs() -> dict:
    """
    Drain the Redis retry queue and replay each entry to PostgreSQL.

    Returns a summary dict:
        {"total": int, "succeeded": int, "failed": int}

    Entries that still fail to write are pushed back onto the queue so
    they survive until the next retry attempt.
    """
    summary = {"total": 0, "succeeded": 0, "failed": 0}

    try:
        redis_url = getattr(settings, "CACHES", {}).get(
            "default", {},
        ).get("LOCATION", "redis://localhost:6379/0")
        client = raw_redis.Redis.from_url(redis_url)
    except Exception:
        logger.error("Could not connect to Redis — retry aborted.", exc_info=True)
        return summary

    # Drain the entire queue into memory first.  This avoids an infinite
    # loop if entries keep failing and getting re-queued.
    entries: list[bytes] = []
    try:
        while True:
            entry = client.lpop(FAILED_LOGS_QUEUE)
            if entry is None:
                break
            entries.append(entry)
    except Exception:
        # Redis went away mid-drain — process whatever we already popped.
        logger.error(
            "Redis read interrupted while draining retry queue.",
            exc_info=True,
        )

    summary["total"] = len(entries)

    for raw_entry in entries:
        try:
            payload = json.loads(raw_entry)
            _write_log_to_db(payload)
            summary["succeeded"] += 1
        except Exception:
            logger.warning(
                "Retry write failed — re-queuing entry.",
                exc_info=True,
            )
            try:
                client.rpush(FAILED_LOGS_QUEUE, raw_entry)
            except Exception:
                logger.error(
                    "Could not re-queue failed entry — entry is lost.",
                    exc_info=True,
                )
            summary["failed"] += 1

    return summary
