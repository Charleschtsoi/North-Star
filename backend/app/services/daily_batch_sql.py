"""SQLAlchemy persistence for daily readings (NS-33 production path)."""

from __future__ import annotations

from datetime import date
from typing import Any
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError

from app.db import session_scope
from app.models.daily_reading import DailyReading
from app.services.daily_batch import (
    DEFAULT_READING_CATEGORY,
    PersistedDailyReading,
)


class SqlDailyReadingRepository:
    """Persist / fetch ``daily_readings`` rows via SQLAlchemy."""

    def get(
        self,
        user_id: UUID,
        reading_date: date,
        *,
        category: str = DEFAULT_READING_CATEGORY,
    ) -> PersistedDailyReading | None:
        with session_scope() as session:
            row = session.scalars(
                select(DailyReading).where(
                    DailyReading.user_id == user_id,
                    DailyReading.reading_date == reading_date,
                    DailyReading.reading_category == category,
                )
            ).first()
            if row is None:
                return None
            return PersistedDailyReading(
                id=row.id,
                user_id=row.user_id,
                reading_date=row.reading_date,
                transit_data=dict(row.transit_data or {}),
                reading_text=row.reading_text or "",
                reading_category=row.reading_category,
                created_new=False,
            )

    def insert(
        self,
        *,
        user_id: UUID,
        reading_date: date,
        transit_data: dict[str, Any],
        reading_text: str,
        category: str = DEFAULT_READING_CATEGORY,
    ) -> PersistedDailyReading:
        # Check-then-insert; unique constraint is the final race guard.
        existing = self.get(user_id, reading_date, category=category)
        if existing is not None:
            return existing

        try:
            with session_scope() as session:
                row = DailyReading(
                    user_id=user_id,
                    reading_date=reading_date,
                    transit_data=transit_data,
                    reading_text=reading_text,
                    reading_category=category,
                )
                session.add(row)
                session.flush()
                return PersistedDailyReading(
                    id=row.id,
                    user_id=row.user_id,
                    reading_date=row.reading_date,
                    transit_data=dict(row.transit_data or {}),
                    reading_text=row.reading_text or "",
                    reading_category=row.reading_category,
                    created_new=True,
                )
        except IntegrityError:
            # Concurrent insert won the unique (user, date, category) race.
            raced = self.get(user_id, reading_date, category=category)
            if raced is None:
                raise
            return raced
