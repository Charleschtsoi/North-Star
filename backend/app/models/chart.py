"""Persisted 命盤 chart payloads (八字 + 紫微) as JSONB."""

from __future__ import annotations

import uuid
from datetime import datetime
from typing import TYPE_CHECKING, Any, Optional

from sqlalchemy import DateTime, ForeignKey, Index, Integer, String, func
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base

if TYPE_CHECKING:
    from app.models.user import User


class Chart(Base):
    """Serialized dual-system chart for a user.

    ``chart_json`` is PostgreSQL JSONB and must support both 八字 and 紫微
    payloads under stable top-level keys (see ``DUAL_CHART_JSON_EXAMPLE``).
    """

    __tablename__ = "charts"
    __table_args__ = (
        Index("ix_charts_user_id", "user_id"),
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
    chart_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False)
    ming_gong_position: Mapped[Optional[int]] = mapped_column(
        Integer,
        nullable=True,
        doc="命宮 palace index 0–11.",
    )
    zi_wei_position: Mapped[Optional[int]] = mapped_column(
        Integer,
        nullable=True,
        doc="紫微星 palace index 0–11.",
    )
    year_stem: Mapped[Optional[str]] = mapped_column(
        String(1),
        nullable=True,
        doc="Year 天干 character.",
    )
    year_branch: Mapped[Optional[str]] = mapped_column(
        String(1),
        nullable=True,
        doc="Year 地支 character.",
    )
    sihua_school: Mapped[str] = mapped_column(
        String(32),
        nullable=False,
        default="zhongzhou",
        server_default="zhongzhou",
        doc="四化派別 key; default 中州派 (zhongzhou).",
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        nullable=False,
    )

    user: Mapped[User] = relationship("User", back_populates="charts")


# Canonical dual payload shape for API + storage (engines fill values later).
DUAL_CHART_JSON_EXAMPLE: dict[str, Any] = {
    "version": 1,
    "identity": {
        "day_master": "壬水",
        "ming_gong_stars": ["紫微", "天府"],
        "summary": "壬水 · 紫微天府",
    },
    "bazi": {
        "pillars": {
            "year": {"stem": "庚", "branch": "午"},
            "month": {"stem": "壬", "branch": "午"},
            "day": {"stem": "壬", "branch": "寅"},
            "hour": {"stem": "甲", "branch": "辰"},
        },
        "ten_gods": {},
        "five_elements": {"wood": 0, "fire": 0, "earth": 0, "metal": 0, "water": 0},
    },
    "ziwei": {
        "palaces": [],
        "major_stars": [],
        "auxiliary_stars": [],
        "sihua": {"school": "zhongzhou", "transforms": []},
        "brightness": {},
    },
}
