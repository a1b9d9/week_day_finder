from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models


class RequestLog(models.Model):
    """
    Stores one row per API request (search or mobile log).

    Every successful GET /api/search/ writes a log with source="computed" or
    source="cache".  Every POST /api/log/ from the mobile client writes a log
    with source="mobile_cache".

    The table is append-only; rows are never updated or deleted by the
    application.  This makes it safe for concurrent writes from multiple
    stateless API instances behind a load balancer.
    """

    SOURCE_COMPUTED = "computed"
    SOURCE_CACHE = "cache"
    SOURCE_MOBILE_CACHE = "mobile_cache"

    SOURCE_CHOICES = [
        (SOURCE_COMPUTED, "Computed"),
        (SOURCE_CACHE, "Cache"),
        (SOURCE_MOBILE_CACHE, "Mobile Cache"),
    ]

    # SHA-256 hex digest of the normalized query key.
    # Used for fast lookups without scanning all four query fields.
    query_hash = models.CharField(max_length=64, db_index=True)

    day_of_month = models.IntegerField(
        validators=[MinValueValidator(1), MaxValueValidator(31)],
    )
    day_of_week = models.CharField(max_length=10)

    year_start = models.IntegerField()
    year_end = models.IntegerField()

    result_count = models.IntegerField()

    # JSONB list of match objects: [{"year": 2020, "month": 3, "label": "Mar-2020"}, ...]
    results = models.JSONField()

    source = models.CharField(
        max_length=20,
        choices=SOURCE_CHOICES,
        db_index=True,
    )

    # Nullable — only populated when the caller identifies its platform.
    platform = models.CharField(max_length=20, null=True, blank=True)

    # Wall-clock milliseconds the server spent handling the request.
    # Nullable because POST /api/log/ from mobile does not measure server time.
    response_ms = models.IntegerField(null=True, blank=True)

    requested_at = models.DateTimeField(auto_now_add=True, db_index=True)

    class Meta:
        db_table = "request_logs"
        ordering = ["-requested_at"]
        indexes = [
            # Composite index for filtering/analytics across the full query shape.
            models.Index(
                fields=["day_of_month", "day_of_week", "year_start", "year_end"],
                name="idx_query_params",
            ),
        ]
        constraints = [
            models.CheckConstraint(
                condition=models.Q(day_of_month__gte=1, day_of_month__lte=31),
                name="chk_day_of_month_range",
            ),
            models.CheckConstraint(
                condition=models.Q(
                    source__in=["computed", "cache", "mobile_cache"],
                ),
                name="chk_source_value",
            ),
        ]

    def __str__(self):
        return (
            f"{self.day_of_week} {self.day_of_month} "
            f"({self.year_start}-{self.year_end}) "
            f"[{self.source}]"
        )
