"""
Management command to replay failed request logs from the Redis retry queue.

Usage:
    python manage.py retry_failed_logs

When to run:
    Manually after a known PostgreSQL outage, or on a recurring schedule
    via cron / Windows Task Scheduler:

        # Every 5 minutes (Linux cron example)
        */5 * * * * cd /path/to/project && venv/bin/python manage.py retry_failed_logs

How it works:
    1. Connects to Redis and drains the "failed_logs_queue" list.
    2. Attempts to write each entry to PostgreSQL.
    3. Re-queues entries that still fail (e.g. DB is still down).
    4. Prints a summary so the operator can see what happened.

The underlying logic lives in calendar_api.logger.retry_failed_logs() —
this command is a thin CLI wrapper around that function.
"""

from django.core.management.base import BaseCommand

from calendar_api.logger import retry_failed_logs


class Command(BaseCommand):
    help = "Retry writing failed request logs from the Redis queue to PostgreSQL."

    def handle(self, *args, **options):
        self.stdout.write("Starting retry of failed logs...\n")

        summary = retry_failed_logs()

        total = summary["total"]
        succeeded = summary["succeeded"]
        failed = summary["failed"]

        if total == 0:
            self.stdout.write(self.style.SUCCESS("No failed logs in the queue."))
            return

        self.stdout.write(f"  Total entries found:  {total}")
        self.stdout.write(f"  Successfully written: {succeeded}")
        self.stdout.write(f"  Still failing:        {failed}")

        if failed == 0:
            self.stdout.write(self.style.SUCCESS(
                f"\nAll {total} entries replayed successfully."
            ))
        elif succeeded > 0:
            self.stdout.write(self.style.WARNING(
                f"\nPartial success: {succeeded}/{total} written, "
                f"{failed} re-queued for next retry."
            ))
        else:
            self.stdout.write(self.style.ERROR(
                f"\nAll {total} entries failed — they have been re-queued. "
                "Check PostgreSQL connectivity."
            ))
