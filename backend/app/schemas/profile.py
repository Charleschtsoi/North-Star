"""Profile settings schemas (NS-37)."""

from __future__ import annotations

from pydantic import BaseModel, Field


class ProfileSettingsResponse(BaseModel):
    """Persisted (or default) profile preferences for the signed-in user."""

    locale: str = Field(default="zh-TW", description="BCP-47 locale; zh-TW primary.")
    appearance: str = Field(default="dark", description="dark | light; default dark.")


class ProfileSettingsUpdateRequest(BaseModel):
    """Partial update for profile preferences."""

    locale: str | None = Field(default=None, pattern="^(zh-TW|en)$")
    appearance: str | None = Field(default=None, pattern="^(dark|light)$")
