"""Deterministic local composer for interpretation cards + daily insights (NS-38/40).

Produces modern, philosophical copy from injected chart context without
calling an external LLM. The Jinja2 prompt is still rendered so the
generation path is LLM-ready.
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


def compose_daily_insight(
    *,
    one_liner: str,
    day_master: str | None = None,
    day_ganzhi: str | None = None,
    ten_god: str | None = None,
    liuri_palace: str | None = None,
    focus_stars: str | None = None,
    rag_fragment_zh: str | None = None,
    rag_fragment_en: str | None = None,
) -> ComposedCard:
    """Polish a dual-system daily insight from 八字流日 + 紫微流日 cues (NS-40).

    Deterministic stand-in for LLM polish: merges both systems into a short
    modern line while remaining agency-first (maps, not verdicts).
    """
    seed = (one_liner or "").strip()
    dm = (day_master or "").strip()
    gz = (day_ganzhi or "").strip()
    god = (ten_god or "").strip()
    palace = (liuri_palace or "").strip()
    stars = (focus_stars or "").strip()

    bazi_zh = ""
    if dm and gz:
        bazi_zh = f"{dm}遇流日{gz}"
    elif dm:
        bazi_zh = f"日主{dm}"
    elif gz:
        bazi_zh = f"流日{gz}"
    if god:
        if bazi_zh:
            bazi_zh = f"{bazi_zh}·{god}"
        else:
            bazi_zh = f"流日{god}"

    ziwei_zh = ""
    if stars and palace:
        ziwei_zh = f"{stars}入{palace}"
    elif palace:
        ziwei_zh = f"紫微流日宮在{palace}"
    elif stars:
        ziwei_zh = f"流日見{stars}"

    if bazi_zh and ziwei_zh:
        zh = f"{bazi_zh}；{ziwei_zh}。地圖不是判決——選一個焦點就好。"
    elif seed:
        zh = seed if seed.endswith(("。", "！", "？", ".")) else f"{seed}。"
        if bazi_zh or ziwei_zh:
            zh = f"{zh}{'；'.join(p for p in (bazi_zh, ziwei_zh) if p)}。"
    else:
        zh = "八字給節奏，紫微給場域——今天先照顧自己的界限。"

    if rag_fragment_zh:
        # Keep the polish short: append at most a concise grounded clause.
        frag = rag_fragment_zh.strip().rstrip("。．")
        if frag and frag not in zh:
            zh = f"{zh.rstrip('。．')}——{frag}。"

    en_bits: list[str] = []
    if dm or gz or god:
        en_bits.append(
            "BaZi " + " · ".join(p for p in (dm, f"day {gz}" if gz else "", god) if p)
        )
    if stars and palace:
        en_bits.append(f"Zi Wei {stars} in {palace}")
    elif palace:
        en_bits.append(f"Zi Wei palace {palace}")
    elif stars:
        en_bits.append(f"Zi Wei {stars}")
    en = (
        "; ".join(en_bits) + ". A map, not a verdict — pick one focus."
        if en_bits
        else "Today’s dual transit is a tempo cue, not a verdict—pick one focus."
    )
    if rag_fragment_en:
        en = f"{en} {rag_fragment_en.strip()}".strip()

    return ComposedCard(text_zh=zh, text_en=en)
