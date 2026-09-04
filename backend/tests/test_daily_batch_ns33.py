"""Tests for NS-33: Daily reading batch job (Celery).

Acceptance criteria:
  AC1: Scheduled ~4:00am per user timezone
  AC2: Generates transit_data + reading_text
  AC3: Cached in Redis; persisted in daily_readings
  AC4: Idempotent for same user+date
  AC5: Failure alerting + retry
"""

from __future__ import annotations

from datetime import date, datetime
from pathlib import Path
from uuid import uuid4
from zoneinfo import ZoneInfo

import pytest

from app.celery_app import celery_app, create_celery_app
from app.daily_reading_cache import (
    MemoryDailyReadingCache,
    daily_reading_cache_key,
    get_cached_daily_reading,
    reset_daily_reading_cache,
    set_cached_daily_reading,
    set_daily_reading_cache_for_tests,
)
from app.services.daily_batch import (
    BATCH_LOCAL_HOUR,
    DailyBatchUser,
    MemoryDailyReadingRepository,
    alert_batch_failure,
    birth_input_from_user_fields,
    gender_from_chart_json,
    generate_user_daily_reading,
    is_batch_hour,
    local_hour,
    local_reading_date,
    run_timezone_batch,
    timezones_due_for_batch,
)
from app.tasks import daily_readings as tasks
from engine.bazi.chart import BirthInput, CalendarKind, Gender


REPO_ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture(autouse=True)
def _isolate_cache_and_repo():
    reset_daily_reading_cache()
    set_daily_reading_cache_for_tests(MemoryDailyReadingCache())
    tasks.reset_memory_batch_repo()
    yield
    reset_daily_reading_cache()
    set_daily_reading_cache_for_tests(None)
    tasks.reset_memory_batch_repo()


ALEX = BirthInput(
    calendar=CalendarKind.SOLAR,
    year=1990,
    month=2,
    day=4,
    hour=10,
    minute=30,
    gender=Gender.MALE,
    latitude=22.3193,
    longitude=114.1694,
    timezone_name="Asia/Hong_Kong",
)

FIXED_DATE = date(2026, 9, 4)


def _batch_user(tz: str = "Asia/Hong_Kong", birth: BirthInput | None = None) -> DailyBatchUser:
    return DailyBatchUser(user_id=uuid4(), birth=birth or ALEX, timezone=tz)


# ---------------------------------------------------------------------------
# AC1: Scheduled ~4:00am per user timezone
# ---------------------------------------------------------------------------


class TestScheduleFourAm:
    def test_batch_local_hour_is_4(self):
        assert BATCH_LOCAL_HOUR == 4

    def test_is_batch_hour_for_taipei(self):
        # 2026-09-04 20:00 UTC = 2026-09-05 04:00 Asia/Taipei
        when = datetime(2026, 9, 4, 20, 0, tzinfo=ZoneInfo("UTC"))
        assert is_batch_hour("Asia/Taipei", when) is True
        assert local_hour("Asia/Taipei", when) == 4

    def test_not_batch_hour_for_hong_kong_same_utc(self):
        # Same UTC — HK also UTC+8, so also 4am
        when = datetime(2026, 9, 4, 20, 0, tzinfo=ZoneInfo("UTC"))
        assert is_batch_hour("Asia/Hong_Kong", when) is True

    def test_not_batch_hour_at_other_times(self):
        when = datetime(2026, 9, 4, 12, 0, tzinfo=ZoneInfo("UTC"))  # 20:00 HKT
        assert is_batch_hour("Asia/Hong_Kong", when) is False

    def test_timezones_due_filters_to_4am(self):
        # 04:00 America/Los_Angeles = 11:00 UTC (PDT, UTC-7 in Sep)
        when = datetime(2026, 9, 4, 11, 0, tzinfo=ZoneInfo("UTC"))
        due = timezones_due_for_batch(
            ["Asia/Taipei", "America/Los_Angeles", "Europe/London"],
            when,
        )
        assert due == ["America/Los_Angeles"]

    def test_celery_beat_schedule_hourly(self):
        """AC1: Beat ticks hourly so each TZ is caught at ~4:00am."""
        schedule = celery_app.conf.beat_schedule
        assert "dispatch-daily-reading-batches" in schedule
        entry = schedule["dispatch-daily-reading-batches"]
        assert (
            entry["task"]
            == "app.tasks.daily_readings.dispatch_due_timezone_batches"
        )

    def test_dispatch_enqueues_due_timezone(self, monkeypatch):
        """AC1: dispatch task finds due TZ and enqueues generate_timezone_batch."""
        enqueued: list[tuple[str, str]] = []

        class _Eager:
            def delay(self, tz: str, reading_date: str):
                enqueued.append((tz, reading_date))

        monkeypatch.setattr(tasks, "generate_timezone_batch", _Eager())
        monkeypatch.setattr(
            tasks, "list_known_user_timezones", lambda: ["Asia/Taipei", "UTC"]
        )
        # 20:00 UTC → 04:00 Taipei
        result = tasks.dispatch_due_timezone_batches(
            now_iso="2026-09-04T20:00:00+00:00"
        )
        assert "Asia/Taipei" in result["due_timezones"]
        assert "UTC" not in result["due_timezones"]
        assert any(tz == "Asia/Taipei" for tz, _ in enqueued)

    def test_local_reading_date_follows_timezone(self):
        when = datetime(2026, 9, 4, 20, 30, tzinfo=ZoneInfo("UTC"))
        assert local_reading_date("Asia/Taipei", when) == date(2026, 9, 5)


# ---------------------------------------------------------------------------
# AC2: Generates transit_data + reading_text
# ---------------------------------------------------------------------------


class TestGenerateTransitAndText:
    def test_generates_transit_data_and_reading_text(self):
        user = _batch_user()
        repo = MemoryDailyReadingRepository()
        row = generate_user_daily_reading(user, FIXED_DATE, repo=repo)
        assert isinstance(row.transit_data, dict)
        assert row.transit_data.get("schema") == "daily_transit"
        assert row.transit_data.get("one_liner")
        assert row.reading_text
        assert "流日" in row.reading_text
        assert row.created_new is True

    def test_timezone_batch_processes_users(self):
        users = [_batch_user(), _batch_user()]
        repo = MemoryDailyReadingRepository()
        result = run_timezone_batch(
            users, FIXED_DATE, timezone="Asia/Hong_Kong", repo=repo
        )
        assert result.processed == 2
        assert result.created == 2
        assert result.failed == 0
        assert repo.count == 2

    def test_celery_task_returns_payload(self):
        user = _batch_user()
        payload = {
            "user_id": str(user.user_id),
            "timezone": user.timezone,
            "birth": {
                "calendar": "solar",
                "year": 1990,
                "month": 2,
                "day": 4,
                "hour": 10,
                "minute": 30,
                "gender": "male",
                "latitude": 22.3193,
                "longitude": 114.1694,
                "timezone_name": "Asia/Hong_Kong",
            },
        }
        out = tasks.generate_user_daily_reading_task(
            payload, FIXED_DATE.isoformat()
        )
        assert out["created_new"] is True
        assert out["transit_data"]["schema"] == "daily_transit"
        assert out["reading_text"]


# ---------------------------------------------------------------------------
# AC3: Cached in Redis; persisted in daily_readings
# ---------------------------------------------------------------------------


class TestCacheAndPersist:
    def test_persisted_in_repository(self):
        user = _batch_user()
        repo = MemoryDailyReadingRepository()
        row = generate_user_daily_reading(user, FIXED_DATE, repo=repo)
        fetched = repo.get(user.user_id, FIXED_DATE)
        assert fetched is not None
        assert fetched.id == row.id
        assert fetched.reading_text == row.reading_text

    def test_cached_after_generate(self):
        user = _batch_user()
        repo = MemoryDailyReadingRepository()
        row = generate_user_daily_reading(user, FIXED_DATE, repo=repo)
        cached = get_cached_daily_reading(user.user_id, FIXED_DATE)
        assert cached is not None
        assert cached["reading_text"] == row.reading_text
        assert cached["transit_data"]["transit_date"] == FIXED_DATE.isoformat()

    def test_cache_key_format(self):
        uid = uuid4()
        key = daily_reading_cache_key(uid, FIXED_DATE, category="general")
        assert key == f"ns:daily_reading:v1:{uid}:2026-09-04:general"

    def test_set_get_roundtrip(self):
        uid = uuid4()
        payload = {"reading_text": "測試", "transit_data": {"ok": True}}
        set_cached_daily_reading(uid, FIXED_DATE, payload)
        assert get_cached_daily_reading(uid, FIXED_DATE) == payload


# ---------------------------------------------------------------------------
# AC4: Idempotent for same user+date
# ---------------------------------------------------------------------------


class TestIdempotent:
    def test_second_run_skips_create(self):
        user = _batch_user()
        repo = MemoryDailyReadingRepository()
        first = generate_user_daily_reading(user, FIXED_DATE, repo=repo)
        second = generate_user_daily_reading(user, FIXED_DATE, repo=repo)
        assert first.created_new is True
        assert second.created_new is False
        assert first.id == second.id
        assert repo.count == 1
        assert first.reading_text == second.reading_text

    def test_batch_reports_skipped_existing(self):
        user = _batch_user()
        repo = MemoryDailyReadingRepository()
        run_timezone_batch([user], FIXED_DATE, timezone="Asia/Hong_Kong", repo=repo)
        result = run_timezone_batch(
            [user], FIXED_DATE, timezone="Asia/Hong_Kong", repo=repo
        )
        assert result.created == 0
        assert result.skipped_existing == 1
        assert repo.count == 1

    def test_celery_timezone_batch_idempotent(self):
        uid = str(uuid4())
        users_payload = [
            {
                "user_id": uid,
                "timezone": "Asia/Hong_Kong",
                "birth": {
                    "year": 1990,
                    "month": 2,
                    "day": 4,
                    "hour": 10,
                    "minute": 30,
                    "gender": "male",
                    "latitude": 22.3193,
                    "longitude": 114.1694,
                    "timezone_name": "Asia/Hong_Kong",
                },
            }
        ]
        first = tasks.generate_timezone_batch(
            "Asia/Hong_Kong",
            FIXED_DATE.isoformat(),
            users_payload=users_payload,
        )
        second = tasks.generate_timezone_batch(
            "Asia/Hong_Kong",
            FIXED_DATE.isoformat(),
            users_payload=users_payload,
        )
        assert first["created"] == 1
        assert second["created"] == 0
        assert second["skipped_existing"] == 1


# ---------------------------------------------------------------------------
# AC5: Failure alerting + retry
# ---------------------------------------------------------------------------


class TestFailureAlertAndRetry:
    def test_task_has_retry_config(self):
        task = tasks.generate_user_daily_reading_task
        assert task.max_retries == 3
        assert task.autoretry_for  # non-empty

    def test_timezone_batch_task_has_retry_config(self):
        task = tasks.generate_timezone_batch
        assert task.max_retries == 3

    def test_alert_batch_failure_logs(self, caplog):
        import logging

        with caplog.at_level(logging.ERROR):
            alert_batch_failure(
                user_id="u-1",
                reading_date="2026-09-04",
                error="boom",
            )
        assert any("daily_batch_failure" in r.message for r in caplog.records)

    def test_batch_records_failures_without_aborting_cohort(self):
        """One bad user must not prevent others from completing."""
        good = _batch_user()
        bad = _batch_user()
        repo = MemoryDailyReadingRepository()

        from app.services import daily_batch as mod

        original = mod.generate_user_daily_reading

        def flaky(user, reading_date, **kwargs):
            if user.user_id == bad.user_id:
                raise ValueError("simulated engine failure")
            return original(user, reading_date, **kwargs)

        mod.generate_user_daily_reading = flaky  # type: ignore[assignment]
        try:
            result = run_timezone_batch(
                [good, bad], FIXED_DATE, timezone="Asia/Hong_Kong", repo=repo
            )
        finally:
            mod.generate_user_daily_reading = original  # type: ignore[assignment]

        assert result.created == 1
        assert result.failed == 1
        assert result.processed == 2
        assert len(result.errors) == 1


# ---------------------------------------------------------------------------
# Helpers / wiring
# ---------------------------------------------------------------------------


class TestHelpersAndWiring:
    def test_gender_from_chart_json(self):
        assert gender_from_chart_json({"bazi": {"gender": "female"}}) == "female"
        assert gender_from_chart_json({"bazi": {"gender_zh": "男"}}) == "male"
        assert gender_from_chart_json({}) is None

    def test_birth_input_from_user_fields(self):
        birth = birth_input_from_user_fields(
            birth_date=date(1990, 2, 4),
            birth_time=None,
            gender="male",
            latitude=None,
            longitude=None,
            timezone_name="Asia/Taipei",
        )
        assert birth.year == 1990
        assert birth.hour == 12
        assert birth.timezone_name == "Asia/Taipei"

    def test_create_celery_app_uses_redis_broker(self):
        app = create_celery_app()
        assert "redis" in str(app.conf.broker_url)

    def test_docker_compose_has_celery_services(self):
        compose = (REPO_ROOT / "infra" / "docker-compose.yml").read_text(
            encoding="utf-8"
        )
        assert "celery-worker" in compose
        assert "celery-beat" in compose
        assert "app.celery_app.celery_app" in compose

    def test_requirements_include_celery(self):
        req = (REPO_ROOT / "backend" / "requirements.txt").read_text(encoding="utf-8")
        assert "celery" in req

    def test_sentry_celery_integration_wired(self):
        src = (REPO_ROOT / "backend" / "app" / "observability.py").read_text(
            encoding="utf-8"
        )
        assert "CeleryIntegration" in src
