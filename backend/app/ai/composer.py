"""Deterministic local composer for interpretation cards (NS-38).

Produces modern, philosophical copy from injected chart context without
calling an external LLM. The Jinja2 prompt is still rendered so the
generation path is LLM-ready (NS-39/40 can swap the composer).
"""

from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True, slots=True)
class ComposedCard:
    """Bilingual-ready interpretation card text."""

    text_zh: str
    text_en: str


_BRIGHTNESS_ZH: dict[str, str] = {
    "廟": "能較完整展開本質",
    "旺": "氣勢偏足，適合主動一點",
    "得": "有發揮空間，不必硬撐",
    "利": "順勢而為會比較舒服",
    "平": "平平常常也是一種穩定",
    "不": "需要更多照顧與節奏",
    "陷": "先向內整理，再向外用力",
}

_BRIGHTNESS_EN: dict[str, str] = {
    "廟": "can express its nature more fully",
    "旺": "carries stronger momentum — lean in gently",
    "得": "has room to work without forcing",
    "利": "flows better when you follow the grain",
    "平": "steady is still a kind of strength",
    "不": "asks for more care and pacing",
    "陷": "turn inward first, then push outward",
}

_SIHUA_ZH: dict[str, str] = {
    "化祿": "化祿像一扇門——資源與機會靠近時，記得選你真正想要的",
    "化權": "化權提醒你：影響力來自清晰的邊界，不是更大聲",
    "化科": "化科偏名聲與方法——把複雜說清楚，就是一種力量",
    "化忌": "化忌不是詛咒，是提醒：別在今天硬談不該硬談的事",
}

_SIHUA_EN: dict[str, str] = {
    "化祿": "化祿 (Hua Lu) opens a door — when resources appear, choose what you actually want",
    "化權": "化權 (Hua Quan) says influence comes from clear boundaries, not volume",
    "化科": "化科 (Hua Ke) favors clarity and craft — naming complexity is power",
    "化忌": "化忌 (Hua Ji) is a tempo cue, not a curse — skip the hard conversation today",
}


def compose_star_card(
    *,
    star_name_zh: str,
    palace_name_zh: str,
    palace_branch_zh: str,
    brightness_zh: str | None,
    sihua_kind_zh: str | None,
) -> ComposedCard:
    """Compose a star-in-palace interpretation card."""
    bright = (brightness_zh or "平").strip() or "平"
    bright_zh = _BRIGHTNESS_ZH.get(bright, _BRIGHTNESS_ZH["平"])
    bright_en = _BRIGHTNESS_EN.get(bright, _BRIGHTNESS_EN["平"])

    zh_parts = [
        f"{star_name_zh}落在你的{palace_name_zh}（{palace_branch_zh}），"
        f"亮度「{bright}」——{bright_zh}。",
        "這是一張地圖上的座標，不是吉凶判決。",
    ]
    en_parts = [
        f"{star_name_zh} sits in your {palace_name_zh} ({palace_branch_zh}); "
        f"brightness 「{bright}」 {bright_en}.",
        "Treat it as a map coordinate, not a verdict.",
    ]

    if sihua_kind_zh:
        zh_parts.insert(1, _SIHUA_ZH.get(sihua_kind_zh, f"{sihua_kind_zh}為這個宮位加了一層節奏。"))
        en_parts.insert(
            1,
            _SIHUA_EN.get(
                sihua_kind_zh,
                f"{sihua_kind_zh} adds another tempo layer to this palace.",
            ),
        )

    return ComposedCard(text_zh="".join(zh_parts), text_en=" ".join(en_parts))


def compose_palace_card(
    *,
    palace_name_zh: str,
    palace_branch_zh: str,
    stars_summary: str | None,
    brightness_zh: str | None,
    sihua_kind_zh: str | None,
) -> ComposedCard:
    """Compose a palace-level interpretation card."""
    stars = (stars_summary or "").strip() or "（空宮）"
    bright = (brightness_zh or "").strip()

    zh = (
        f"{palace_name_zh}（{palace_branch_zh}）描述這個生活領域的質地。"
        f"宮內可見：{stars}。"
    )
    en = (
        f"{palace_name_zh} ({palace_branch_zh}) sketches this life domain. "
        f"Stars present: {stars}."
    )
    if bright:
        zh += f"亮度焦點「{bright}」提示發揮空間。"
        en += f" Brightness focus 「{bright}」 hints at expressive range."
    if sihua_kind_zh:
        zh += _SIHUA_ZH.get(sihua_kind_zh, f"{sihua_kind_zh}在此宮留下痕跡。")
        en += " " + _SIHUA_EN.get(
            sihua_kind_zh, f"{sihua_kind_zh} leaves a mark here."
        )
    zh += "三方四正是相關宮的對話，不是單獨的判決。"
    en += " 三方四正 (san-fang) is a conversation among related palaces, not a lone verdict."
    return ComposedCard(text_zh=zh, text_en=en)
