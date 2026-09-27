"""Profile settings schemas (NS-37 / NS-48)."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, Field


class ProfileSettingsResponse(BaseModel):
    """Persisted (or default) profile preferences for the signed-in user."""

    locale: str = Field(default="zh-TW", description="BCP-47 locale; zh-TW primary.")
    appearance: str = Field(default="dark", description="dark | light; default dark.")
    sihua_school: Literal["zhongzhou", "sanhe", "custom"] = Field(
        default="zhongzhou",
        description="四化派別 — Product Spec §5.5; default 中州派 (NS-48).",
    )
    sihua_custom_table: dict[str, dict[str, str]] | None = Field(
        default=None,
        description="Custom stem→祿權科忌 map when sihua_school=custom.",
    )


class ProfileSettingsUpdateRequest(BaseModel):
    """Partial update for profile preferences."""

    locale: str | None = Field(default=None, pattern="^(zh-TW|en)$")
    appearance: str | None = Field(default=None, pattern="^(dark|light)$")
    sihua_school: Literal["zhongzhou", "sanhe", "custom"] | None = None
    sihua_custom_table: dict[str, dict[str, str]] | None = None
