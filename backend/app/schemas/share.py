"""Pydantic schemas for IG Stories share cards (NS-46)."""

from __future__ import annotations

from typing import Any, Literal

from pydantic import BaseModel, Field, field_validator


class ShareCardRequest(BaseModel):
    """Client request to generate a dark Stories share card.

    Only ``display_name`` may identify the person — no birth/contact PII.
    NS-131: ``headline`` is the one calm sentence; ``weather_label`` (or
    ``body``) is the optional ≤1 agency band when the client opts in.
    """

    display_name: str = Field(default="", max_length=24)
    headline: str = Field(..., min_length=1, max_length=80)
    body: str = Field(
        default="",
        max_length=160,
        description="Legacy/optional weather band text when weather_label unset",
    )
    identity_line: str = Field(
        default="",
        max_length=40,
        description="Optional 日主·命宮 identity (not birth PII)",
    )
    weather_label: str = Field(
        default="",
        max_length=160,
        description="Optional ≤1 agency band (NS-131 「附上今日氣象」)",
    )
    card_kind: Literal["daily", "chart"] = "daily"
    # Explicitly rejected if clients accidentally send birth fields.
    extra: dict[str, Any] | None = Field(
        default=None,
        description="Must not contain birth/contact PII keys",
    )

    @field_validator(
        "display_name",
        "headline",
        "body",
        "identity_line",
        "weather_label",
        mode="before",
    )
    @classmethod
    def strip_str(cls, v: object) -> object:
        if isinstance(v, str):
            return v.strip()
        return v


class ShareCardResponse(BaseModel):
    """Generated card pointing at S3 / local share-assets CDN URL."""

    card_id: str
    s3_key: str
    image_url: str
    width: int
    height: int
    aspect_ratio: str
    storage_backend: str
    display_name: str
    card_kind: str
