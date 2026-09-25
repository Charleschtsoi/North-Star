"""Pydantic schemas for IG Stories share cards (NS-46)."""

from __future__ import annotations

from typing import Any, Literal

from pydantic import BaseModel, Field, field_validator


class ShareCardRequest(BaseModel):
    """Client request to generate a dark Stories share card.

    Only ``display_name`` may identify the person — no birth/contact PII.
    """

    display_name: str = Field(default="", max_length=24)
    headline: str = Field(..., min_length=1, max_length=80)
    body: str = Field(default="", max_length=160)
    identity_line: str = Field(
        default="",
        max_length=40,
        description="Optional 日主·命宮 identity (not birth PII)",
    )
    card_kind: Literal["daily", "chart"] = "daily"
    # Explicitly rejected if clients accidentally send birth fields.
    extra: dict[str, Any] | None = Field(
        default=None,
        description="Must not contain birth/contact PII keys",
    )

    @field_validator("display_name", "headline", "body", "identity_line", mode="before")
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
