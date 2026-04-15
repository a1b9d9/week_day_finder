"""
Redis cache helpers for the calendar query system.

Design principle — graceful degradation
───────────────────────────────────────
Redis is a **performance optimisation**, not a correctness requirement.
If Redis is down, restarting, or unreachable the API must still return
correct results by falling back to the algorithm.  Therefore:

  • Every public function in this module catches all exceptions.
  • Failures are logged as warnings so ops can investigate, but they
    never propagate to the caller.
  • get_from_cache() returns None on any failure (same as a cache miss).
  • save_to_cache() silently drops the write on any failure.

This guarantees that a Redis outage degrades response time (cache misses)
but never causes 500 errors or data loss.

Shared Redis across instances
─────────────────────────────
Because we use a single external Redis server, the cache is shared across
all stateless API instances behind the load balancer.  A cache entry
written by instance A is immediately available to instance B.
"""

import json
import logging

from django.conf import settings
from django.core.cache import cache

logger = logging.getLogger(__name__)


def get_from_cache(query_key: str) -> dict | None:
    """
    Look up *query_key* in Redis and return the deserialised result dict.

    Returns None when the key does not exist **or** when Redis is
    unreachable.  The caller does not need to distinguish between the
    two — both mean "run the algorithm".
    """
    try:
        raw = cache.get(query_key)
        if raw is None:
            return None
        return json.loads(raw)
    except Exception:
        logger.warning(
            "Redis read failed for key '%s' — falling back to computation.",
            query_key,
            exc_info=True,
        )
        return None


def save_to_cache(query_key: str, data: dict) -> None:
    """
    Serialise *data* as JSON and store it in Redis under *query_key*.

    TTL is read from ``settings.REDIS_TTL_SECONDS`` (default 86 400 s = 1 day).
    If Redis is unreachable the write is silently dropped — the next
    identical request will simply recompute and try to cache again.
    """
    try:
        ttl = getattr(settings, "REDIS_TTL_SECONDS", 86400)
        cache.set(query_key, json.dumps(data), timeout=ttl)
    except Exception:
        logger.warning(
            "Redis write failed for key '%s' — result will not be cached.",
            query_key,
            exc_info=True,
        )
