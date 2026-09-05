"""User account + birth data for 八字 / 紫微 chart generation."""

from __future__ import annotations

import enum
import uuid
from datetime import date, datetime, time
from decimal import Decimal
from typing import TYPE_CHECKING, Optional

from sqlalchemy import Date, DateTime, Enum, Numeric, String, Text, Time
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, TimestampMixin

if TYPE_CHECKING:
    from app.models.chart import Chart
    from app.models.daily_reading import DailyReading
    from app.models.push_device import PushDevice


class BirthTimePrecision(str, enum.Enum):
    """How precisely birth time (出生時間) is known.

    - exact: wall-clock time known (minute-level) — preferred for 紫微
    - shichen: only 時辰 (two-hour branch) known
    - unknown: time unavailable; engines must document assumptions
    """

    exact = "exact"
    shichen = "shichen"
    unknown = "unknown"


class User(Base, TimestampMixin):
    """App user with birth fields required by dual 命理 engines."""

    __tablename__ = "users"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    email: Mapped[Optional[str]] = mapped_column(String(320), unique=True, nullable=True)
    display_name: Mapped[Optional[str]] = mapped_column(String(120), nullable=True)

    # Birth data (出生資料) — shared by 八字 + 紫微
    birth_date: Mapped[Optional[date]] = mapped_column(Date, nullable=True)
    birth_time: Mapped[Optional[time]] = mapped_column(Time, nullable=True)
    birth_time_precision: Mapped[BirthTimePrecision] = mapped_column(
        Enum(
            BirthTimePrecision,
            name="birth_time_precision",
            values_callable=lambda enum_cls: [member.value for member in enum_cls],
        ),
        nullable=False,
        default=BirthTimePrecision.unknown,
        server_default=BirthTimePrecision.unknown.value,
    )
    birth_city: Mapped[Optional[str]] = mapped_column(String(200), nullable=True)
    birth_lat: Mapped[Optional[Decimal]] = mapped_column(Numeric(9, 6), nullable=True)
    birth_lng: Mapped[Optional[Decimal]] = mapped_column(Numeric(9, 6), nullable=True)
    timezone_at_birth: Mapped[Optional[str]] = mapped_column(String(64), nullable=True)

    lunar_birth_date: Mapped[Optional[str]] = mapped_column(
        String(32),
        nullable=True,
        doc="Computed 農曆 birth label (e.g. 一九九〇年閏五月初三).",
    )
    locale: Mapped[str] = mapped_column(
        String(16),
        nullable=False,
        default="zh-TW",
        server_default="zh-TW",
    )
    premium_until: Mapped[Optional[datetime]] = mapped_column(
        DateTime(timezone=True),
        nullable=True,
    )
    apple_sub: Mapped[Optional[str]] = mapped_column(
        String(255),
        unique=True,
        nullable=True,
        doc="Sign in with Apple subject identifier (NS-04).",
    )
    notes: Mapped[Optional[str]] = mapped_column(Text, nullable=True)

    charts: Mapped[list[Chart]] = relationship(
        "Chart",
        back_populates="user",
        cascade="all, delete-orphan",
    )
    daily_readings: Mapped[list[DailyReading]] = relationship(
        "DailyReading",
        back_populates="user",
        cascade="all, delete-orphan",
    )
    push_devices: Mapped[list["PushDevice"]] = relationship(
        "PushDevice",
        back_populates="user",
        cascade="all, delete-orphan",
    )
