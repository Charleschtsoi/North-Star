"""IG Stories share-card image generation (NS-46 delivery + NS-131 composition).

Renders a dark 水墨 card at Instagram Stories aspect ratio (9:16),
uploads via :mod:`app.services.share_storage`, and never embeds PII
beyond the caller-chosen display name.

NS-131 composition contract: sentence-first by default; meters / 忌 lists
hidden; optional ≤1 agency weather band via ``weather_label`` (off unless
the client opts in).
"""

from __future__ import annotations

import io
import re
import uuid
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw, ImageFont

from app.services.share_storage import ShareStorage, get_share_storage

# Instagram Stories friendly canvas (9:16).
STORIES_WIDTH = 1080
STORIES_HEIGHT = 1920
STORIES_ASPECT_RATIO = "9:16"
STORIES_ASPECT_FLOAT = STORIES_WIDTH / STORIES_HEIGHT  # 0.5625

# Spec §4.1 tokens
INK = (26, 26, 26)  # #1A1A1A
PARCHMENT = (245, 240, 232)  # #F5F0E8
GOLD = (212, 175, 55)  # #D4AF37
CINNABAR = (196, 30, 58)  # #C41E3A

# Default composition template id (NS-131).
COMPOSITION_TEMPLATE_SENTENCE_FIRST = "sentence_first"

# Fields that must never appear on a share card (AC4).
_PII_KEYS = frozenset(
    {
        "birth_date",
        "birth_time",
        "birth_city",
        "city",
        "city_name",
        "lat",
        "lng",
        "latitude",
        "longitude",
        "email",
        "phone",
        "apple_sub",
        "user_id",
        "identity_token",
        "address",
        "full_name",
        "real_name",
        "timezone",
        "timezone_at_birth",
    }
)

# Soft ban list for rasterized text (NS-131 / NS-51 wellness).
_BANNED_FRAGMENTS = (
    "大吉",
    "大凶",
    "再不看會",
    "不看就",
    "錯過就",
    "FOMO",
    "share to unlock",
    "share or lose",
    "分享才能解鎖",
    "算命師預約",
    "marketplace",
    "beichen.app/premium",
    "northstar.app/pay",
    "保證獲利",
    "必賺",
    "治病",
    "會死",
    "今日可選",
    "今日緩一緩",
)

_EMAIL_RE = re.compile(r"[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}", re.I)
_PHONE_RE = re.compile(r"(?<!\d)(?:\+?\d[\d\- ]{7,}\d)")

_CJK_FONT_CANDIDATES = (
    Path("/usr/share/fonts/truetype/wqy/wqy-microhei.ttc"),
    Path("/usr/share/fonts/truetype/droid/DroidSansFallbackFull.ttf"),
    Path("/System/Library/Fonts/PingFang.ttc"),
    Path("/System/Library/Fonts/STHeiti Light.ttc"),
)


@dataclass(frozen=True, slots=True)
class ShareCardPayload:
    """Safe content for a shareable daily/chart card (sentence-first)."""

    display_name: str
    headline: str
    body: str
    identity_line: str
    card_kind: str  # "daily" | "chart"
    weather_label: str = ""

    def to_public_dict(self) -> dict[str, Any]:
        return {
            "display_name": self.display_name,
            "headline": self.headline,
            "body": self.body,
            "identity_line": self.identity_line,
            "card_kind": self.card_kind,
            "weather_label": self.weather_label,
            "composition_template": COMPOSITION_TEMPLATE_SENTENCE_FIRST,
        }

    def rasterized_text_blob(self) -> str:
        """All strings painted onto the Stories PNG (snapshot contract)."""
        kind_label = "今日指引" if self.card_kind == "daily" else "命盤名片"
        parts = [
            "北辰",
            kind_label,
            self.display_name,
            self.identity_line,
            self.headline,
            self.weather_label or self.body,
            "生活觀察 · 非占卜",
        ]
        return "\n".join(p for p in parts if p)


@dataclass(frozen=True, slots=True)
class ShareCardResult:
    """Generated card metadata after storage."""

    card_id: str
    s3_key: str
    image_url: str
    width: int
    height: int
    aspect_ratio: str
    storage_backend: str
    payload: ShareCardPayload

    def to_dict(self) -> dict[str, Any]:
        return {
            "card_id": self.card_id,
            "s3_key": self.s3_key,
            "image_url": self.image_url,
            "width": self.width,
            "height": self.height,
            "aspect_ratio": self.aspect_ratio,
            "storage_backend": self.storage_backend,
            "display_name": self.payload.display_name,
            "card_kind": self.payload.card_kind,
        }


class ShareCardPIIError(ValueError):
    """Raised when request content would leak PII onto a share card."""


class ShareCardCompositionError(ValueError):
    """Raised when request content violates NS-131 composition ethics."""


def sanitize_display_name(raw: str | None) -> str:
    """Keep only a short chosen display name (no email/phone)."""
    name = (raw or "").strip()
    if not name:
        return ""
    if _EMAIL_RE.search(name) or _PHONE_RE.search(name):
        raise ShareCardPIIError("display_name must not contain email or phone")
    # Cap length for Stories composition.
    return name[:24]


def assert_no_pii(extra: dict[str, Any] | None) -> None:
    """Reject any payload keys that look like birth/contact PII."""
    if not extra:
        return
    for key in extra:
        lowered = str(key).lower()
        if lowered in _PII_KEYS or any(p in lowered for p in ("birth", "email", "phone", "lat", "lng")):
            raise ShareCardPIIError(f"PII field not allowed on share cards: {key}")


def contains_banned_fragment(text: str) -> bool:
    """True when text includes FOMO / marketplace / medical-financial bans."""
    lower = (text or "").lower()
    return any(frag.lower() in lower for frag in _BANNED_FRAGMENTS)


def assert_composition_safe(blob: str, *, allow_weather_band: bool = False) -> None:
    """Reject meter dumps, 忌 columns, percents, and banned sharebait (NS-131)."""
    if contains_banned_fragment(blob):
        raise ShareCardCompositionError("banned fragment in share composition")
    if "%" in blob:
        raise ShareCardCompositionError("percent grades are not allowed on share cards")
    # Full four-meter dump
    meter_hits = sum(1 for t in ("事業", "感情", "體力", "心情") if t in blob)
    if meter_hits >= 3 and not allow_weather_band:
        raise ShareCardCompositionError("meter grid dump not allowed on share cards")
    if meter_hits >= 3 and allow_weather_band:
        # Even with weather band, never dump three+ domain titles.
        raise ShareCardCompositionError("meter grid dump not allowed on share cards")
    if "今日可選" in blob or "今日緩一緩" in blob:
        raise ShareCardCompositionError("宜忌 list chrome not allowed on share cards")
    if "blur" in blob.lower() or "teaser" in blob.lower():
        raise ShareCardCompositionError("blur-teaser half-cards are banned")


def default_raster_hides_meters_and_ji(blob: str) -> bool:
    """Snapshot helper — default PNG text must hide meters / 忌 columns."""
    if all(t in blob for t in ("事業", "感情", "體力", "心情")):
        return False
    if "今日可選" in blob or "今日緩一緩" in blob:
        return False
    if "%" in blob:
        return False
    if "忌列" in blob:
        return False
    if "blur" in blob.lower() or "teaser" in blob.lower():
        return False
    return True


def build_payload(
    *,
    display_name: str | None,
    headline: str,
    body: str = "",
    identity_line: str = "",
    card_kind: str = "daily",
    weather_label: str | None = None,
    forbidden_extra: dict[str, Any] | None = None,
) -> ShareCardPayload:
    """Validate + normalize share content (NS-46 PII + NS-131 composition)."""
    assert_no_pii(forbidden_extra)
    kind = card_kind if card_kind in {"daily", "chart"} else "daily"
    safe_name = sanitize_display_name(display_name)
    safe_headline = (headline or "").strip()[:80] or "今日一句"
    # NS-131: body is reserved for the optional weather band (or empty).
    # Prefer explicit weather_label; fall back to body for older clients that
    # already put the band text there when opted in.
    raw_weather = (weather_label if weather_label is not None else body) or ""
    safe_weather = raw_weather.strip()[:160]
    # Strip accidental long body dumps when weather is empty (sentence-first).
    if not safe_weather:
        safe_body = ""
    else:
        safe_body = safe_weather
    safe_identity = (identity_line or "").strip()[:40]
    # Identity line may include 日主·命宮 (not birth PII); strip accidental emails.
    if _EMAIL_RE.search(safe_identity) or _PHONE_RE.search(safe_identity):
        raise ShareCardPIIError("identity_line must not contain email or phone")

    payload = ShareCardPayload(
        display_name=safe_name,
        headline=safe_headline,
        body=safe_body,
        identity_line=safe_identity,
        card_kind=kind,
        weather_label=safe_weather,
    )
    assert_composition_safe(
        payload.rasterized_text_blob(),
        allow_weather_band=bool(safe_weather),
    )
    return payload


def _load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for path in _CJK_FONT_CANDIDATES:
        if path.is_file():
            try:
                return ImageFont.truetype(str(path), size=size)
            except OSError:
                continue
    return ImageFont.load_default()


def _wrap(draw: ImageDraw.ImageDraw, text: str, font: ImageFont.ImageFont, max_width: int) -> list[str]:
    """Simple CJK-aware wrap by character."""
    if not text:
        return []
    lines: list[str] = []
    current = ""
    for ch in text:
        trial = current + ch
        bbox = draw.textbbox((0, 0), trial, font=font)
        if bbox[2] - bbox[0] <= max_width:
            current = trial
        else:
            if current:
                lines.append(current)
            current = ch
    if current:
        lines.append(current)
    return lines


def render_share_card_png(payload: ShareCardPayload) -> bytes:
    """Paint a dark Stories card and return PNG bytes (NS-46 AC1/AC3 + NS-131).

    Sentence-first: brand → identity → 「今日一句」. Optional weather band only
    when ``weather_label`` / body is set — never meter bars or 忌 columns.
    """
    # Re-assert composition before paint (defense in depth for snapshot fixtures).
    assert_composition_safe(
        payload.rasterized_text_blob(),
        allow_weather_band=bool(payload.weather_label or payload.body),
    )

    img = Image.new("RGB", (STORIES_WIDTH, STORIES_HEIGHT), INK)
    draw = ImageDraw.Draw(img)

    # Subtle gold frame inset
    margin = 64
    draw.rectangle(
        [margin, margin, STORIES_WIDTH - margin, STORIES_HEIGHT - margin],
        outline=GOLD,
        width=2,
    )

    brand_font = _load_font(72)
    caption_font = _load_font(36)
    display_font = _load_font(96)
    body_font = _load_font(44)
    footer_font = _load_font(28)

    # Brand
    draw.text((margin + 48, margin + 80), "北辰", font=brand_font, fill=PARCHMENT)
    kind_label = "今日指引" if payload.card_kind == "daily" else "命盤名片"
    draw.text(
        (margin + 48, margin + 170),
        kind_label,
        font=caption_font,
        fill=GOLD,
    )

    # Optional display name only (AC4)
    y = margin + 280
    if payload.display_name:
        draw.text(
            (margin + 48, y),
            payload.display_name,
            font=caption_font,
            fill=GOLD,
        )
        y += 70

    if payload.identity_line:
        draw.text(
            (margin + 48, y),
            payload.identity_line,
            font=caption_font,
            fill=CINNABAR,
        )
        y += 90

    # Headline — the one calm sentence
    max_text = STORIES_WIDTH - 2 * margin - 96
    for line in _wrap(draw, payload.headline, display_font, max_text)[:4]:
        draw.text((margin + 48, y), line, font=display_font, fill=PARCHMENT)
        y += 110

    # Optional ≤1 agency weather band (NS-131 toggle) — never meter glyphs.
    weather = (payload.weather_label or payload.body or "").strip()
    if weather:
        y += 40
        for line in _wrap(draw, weather, body_font, max_text)[:2]:
            draw.text((margin + 48, y), line, font=body_font, fill=GOLD)
            y += 64

    # Footer — wellness framing, no superstition marketplace
    footer = "生活觀察 · 非占卜"
    draw.text(
        (margin + 48, STORIES_HEIGHT - margin - 100),
        footer,
        font=footer_font,
        fill=GOLD,
    )

    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def generate_and_store_share_card(
    payload: ShareCardPayload,
    *,
    storage: ShareStorage | None = None,
    user_key: str = "anon",
) -> ShareCardResult:
    """Render PNG + upload to S3 (or local share-assets fallback)."""
    store = storage or get_share_storage()
    card_id = str(uuid.uuid4())
    png = render_share_card_png(payload)
    key = store.build_key(user_key=user_key, card_id=card_id, card_kind=payload.card_kind)
    uploaded = store.put_bytes(key, png, content_type="image/png")
    return ShareCardResult(
        card_id=card_id,
        s3_key=uploaded.key,
        image_url=uploaded.url,
        width=STORIES_WIDTH,
        height=STORIES_HEIGHT,
        aspect_ratio=STORIES_ASPECT_RATIO,
        storage_backend=uploaded.backend,
        payload=payload,
    )
