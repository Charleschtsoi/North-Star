"""Daily AI readings (每日解讀) persisted per user + calendar date."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from typing import TYPE_CHECKING, Any

from sqlalchemy import Date, DateTime, ForeignKey, Index, String, Text, UniqueConstraint, func
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base

if TYPE_CHECKING:
    from app.models.user import User


class DailyReading(Base):
    """One personalized daily reading row (八字流日 + 紫微流日 context)."""

    __tablename__ = "daily_readings"
    __table_args__ = (
        UniqueConstraint("user_id", "reading_date", "reading_category", name="uq_daily_readings_user_date_category"),
        Index("ix_daily_readings_user_id_reading_date", "user_id", "reading_date"),
        Index("ix_daily_readings_reading_date", "reading_date"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="CASCADE"),
        nullable=False,
    )
    reading_date: Mapped[date] = mapped_column(Date, nullable=False)
    transit_data: Mapped[dict[str, Any]] = mapped_column(
        JSONB,
        nullable=False,
        default=dict,
        server_default="{}",
        doc="流日 overlay facts from both engines.",
    )
    reading_text: Mapped[str] = mapped_column(Text, nullable=False, default="")
    reading_category: Mapped[str] = mapped_column(
        String(32),
        nullable=False,
        default="general",
        server_default="general",
        doc="general | love | career | finance (or 繁中 keys later).",
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        nullable=False,
    )

    user: Mapped[User] = relationship("User", back_populates="daily_readings")
