"""APNs device tokens + daily push preference (NS-34)."""

from __future__ import annotations

import uuid
from datetime import datetime
from typing import TYPE_CHECKING, Optional

from sqlalchemy import Boolean, DateTime, ForeignKey, Index, String, UniqueConstraint, func
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base

if TYPE_CHECKING:
    from app.models.user import User


class PushDevice(Base):
    """One iOS APNs token registration for a user.

    ``timezone`` is the device IANA zone used to target ~08:00 local delivery.
    """

    __tablename__ = "push_devices"
    __table_args__ = (
        UniqueConstraint("apns_token", name="uq_push_devices_apns_token"),
        Index("ix_push_devices_user_id", "user_id"),
        Index("ix_push_devices_timezone_enabled", "timezone", "daily_push_enabled"),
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
    apns_token: Mapped[str] = mapped_column(String(256), nullable=False)
    platform: Mapped[str] = mapped_column(
        String(16),
        nullable=False,
        default="ios",
        server_default="ios",
    )
    timezone: Mapped[str] = mapped_column(
        String(64),
        nullable=False,
        default="Asia/Taipei",
        server_default="Asia/Taipei",
        doc="IANA timezone for ~08:00 local morning push.",
    )
    daily_push_enabled: Mapped[bool] = mapped_column(
        Boolean,
        nullable=False,
        default=True,
        server_default="true",
    )
    environment: Mapped[str] = mapped_column(
        String(16),
        nullable=False,
        default="sandbox",
        server_default="sandbox",
        doc="APNs environment: sandbox | production.",
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        nullable=False,
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        onupdate=func.now(),
        nullable=False,
    )
    last_sent_on: Mapped[Optional[str]] = mapped_column(
        String(10),
        nullable=True,
        doc="YYYY-MM-DD local date of last successful morning push (idempotency).",
    )

    user: Mapped[User] = relationship("User", back_populates="push_devices")
