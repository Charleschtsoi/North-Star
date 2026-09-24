"""雙盤 cross-analysis AI reports (NS-45 / Product Spec §2.3).

Merges 八字 + 紫微 into unified life-theme summaries (財運/事業/感情/健康),
highlights shared themes, and surfaces both perspectives when systems diverge.
Premium-gated via ``cross_analysis`` entitlement.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Literal
from uuid import UUID

from app.ai.prompts import render_cross_analysis_prompt
from app.ai.rag.retrieve import format_rag_context, retrieve_for_qa
from app.ai.safety import moderate_output, sanitize_interpretation

ThemeKey = Literal["財運", "事業", "感情", "健康"]
Polarity = Literal["supportive", "challenging", "neutral"]
SystemKind = Literal["bazi", "ziwei"]

THEMES: tuple[ThemeKey, ...] = ("財運", "事業", "感情", "健康")

# Palaces mapped to life themes (紫微).
_THEME_PALACES: dict[ThemeKey, str] = {
    "財運": "財帛",
    "事業": "官祿",
    "感情": "夫妻",
    "健康": "疾厄",
}


@dataclass(frozen=True, slots=True)
class ThemeSignal:
    """Per-theme dual-system signal used for merge + conflict detection."""

    theme: ThemeKey
    bazi_signal: str
    ziwei_signal: str
    bazi_polarity: Polarity = "neutral"
    ziwei_polarity: Polarity = "neutral"


@dataclass(frozen=True, slots=True)
class CrossChartContext:
    """Natal context for grounding the cross-analysis report."""

    day_master: str | None = None
    pillars_summary: str | None = None
    shishen_summary: str | None = None
    day_master_strength: str | None = None
    wuxing_balance: str | None = None
    ming_gong_stars: str | None = None
    cai_bo: str | None = None
    guan_lu: str | None = None
    fu_qi: str | None = None
    ji_e: str | None = None
    dual_identity: str | None = None

    def palace_for(self, theme: ThemeKey) -> str:
        mapping = {
            "財運": self.cai_bo,
            "事業": self.guan_lu,
            "感情": self.fu_qi,
            "健康": self.ji_e,
        }
        return (mapping[theme] or "").strip()

    def as_prompt_dict(self) -> dict[str, str]:
        return {
            "day_master": (self.day_master or "").strip(),
            "pillars_summary": (self.pillars_summary or "").strip(),
            "shishen_summary": (self.shishen_summary or "").strip(),
            "day_master_strength": (self.day_master_strength or "").strip(),
            "wuxing_balance": (self.wuxing_balance or "").strip(),
            "ming_gong_stars": (self.ming_gong_stars or "").strip(),
            "cai_bo": (self.cai_bo or "").strip(),
            "guan_lu": (self.guan_lu or "").strip(),
            "fu_qi": (self.fu_qi or "").strip(),
            "ji_e": (self.ji_e or "").strip(),
            "dual_identity": (self.dual_identity or "").strip(),
        }


@dataclass(frozen=True, slots=True)
class ThemeReport:
    """One life-theme block in the cross-analysis report."""

    theme: ThemeKey
    unified_zh: str
    unified_en: str
    diverged: bool
    bazi_perspective_zh: str
    bazi_perspective_en: str
    ziwei_perspective_zh: str
    ziwei_perspective_en: str
    shared_highlights: tuple[str, ...]
    bazi_signal: str
    ziwei_signal: str
    bazi_polarity: Polarity
    ziwei_polarity: Polarity

    def to_dict(self) -> dict:
        return {
            "theme": self.theme,
            "unified_zh": self.unified_zh,
            "unified_en": self.unified_en,
            "diverged": self.diverged,
            "bazi_perspective_zh": self.bazi_perspective_zh,
            "bazi_perspective_en": self.bazi_perspective_en,
            "ziwei_perspective_zh": self.ziwei_perspective_zh,
            "ziwei_perspective_en": self.ziwei_perspective_en,
            "shared_highlights": list(self.shared_highlights),
            "bazi_signal": self.bazi_signal,
            "ziwei_signal": self.ziwei_signal,
            "bazi_polarity": self.bazi_polarity,
            "ziwei_polarity": self.ziwei_polarity,
        }


@dataclass(frozen=True, slots=True)
class CrossAnalysisResult:
    """API-facing dual-chart cross-analysis payload."""

    dual_identity: str
    themes: tuple[ThemeReport, ...]
    shared_theme_labels: tuple[str, ...]
    diverged_themes: tuple[ThemeKey, ...]
    systems_cited: tuple[SystemKind, ...]
    rag_chunk_ids: tuple[str, ...]
    safety_passed: bool
    grounded: bool
    prompt: str

    def primary_summary(self, locale: str) -> str:
        parts = []
        for t in self.themes:
            text = t.unified_en if locale.lower().startswith("en") else t.unified_zh
            parts.append(f"【{t.theme}】{text}")
        return "\n\n".join(parts)


class CrossAnalysisPremiumRequired(Exception):
    """Raised when a free-tier user requests premium 雙盤 cross-analysis."""

    def __init__(self) -> None:
        super().__init__("cross_analysis_premium_required")


def signals_diverge(bazi: Polarity, ziwei: Polarity) -> bool:
    """True when one system is supportive and the other challenging."""
    pair = {bazi, ziwei}
    return "supportive" in pair and "challenging" in pair


def infer_polarity(signal: str) -> Polarity:
    """Heuristic polarity from signal text (祿/旺/廟 vs 忌/陷/沖)."""
    s = (signal or "").strip()
    if not s:
        return "neutral"
    # Order matters: check explicit 四化 and strong challenge marks first.
    if any(m in s for m in ("化忌", "陷", "沖", "刑", "害", "偏弱")):
        return "challenging"
    if "弱" in s and "不弱" not in s and "偏強" not in s:
        return "challenging"
    if any(m in s for m in ("化祿", "化權", "化科", "廟", "旺", "偏強")):
        return "supportive"
    if "煞" in s:
        return "challenging"
    if any(m in s for m in ("祿", "輔", "強")):
        return "supportive"
    return "neutral"


def default_signals(ctx: CrossChartContext) -> list[ThemeSignal]:
    """Build theme signals from chart context when the client omits them."""
    shishen = (ctx.shishen_summary or "").strip() or "十神未標"
    strength = (ctx.day_master_strength or "").strip() or "日主強弱未知"
    wuxing = (ctx.wuxing_balance or "").strip() or "五行未標"

    bazi_by_theme: dict[ThemeKey, str] = {
        "財運": f"八字財星／食傷：{shishen}",
        "事業": f"八字官殺／印星：{shishen}",
        "感情": f"八字配偶星／桃花氣：{shishen}",
        "健康": f"日主{strength}；五行{wuxing}",
    }

    out: list[ThemeSignal] = []
    for theme in THEMES:
        palace = _THEME_PALACES[theme]
        ziwei_raw = ctx.palace_for(theme) or f"{palace}宮未標"
        ziwei_signal = f"{palace}宮：{ziwei_raw}"
        bazi_signal = bazi_by_theme[theme]
        out.append(
            ThemeSignal(
                theme=theme,
                bazi_signal=bazi_signal,
                ziwei_signal=ziwei_signal,
                bazi_polarity=infer_polarity(bazi_signal),
                ziwei_polarity=infer_polarity(ziwei_signal),
            )
        )
    return out


def _shared_highlights(signal: ThemeSignal, ctx: CrossChartContext) -> tuple[str, ...]:
    """Labels that appear as shared theme anchors in the 對照 UI."""
    highlights: list[str] = []
    if ctx.day_master:
        highlights.append(f"日主{ctx.day_master}")
    if ctx.ming_gong_stars:
        highlights.append(f"命宮{ctx.ming_gong_stars}")
    palace = _THEME_PALACES[signal.theme]
    highlights.append(f"{palace}×{signal.theme}")
    if not signals_diverge(signal.bazi_polarity, signal.ziwei_polarity):
        if signal.bazi_polarity == "supportive" and signal.ziwei_polarity == "supportive":
            highlights.append("雙盤同頻 · 順勢")
        elif (
            signal.bazi_polarity == "challenging"
            and signal.ziwei_polarity == "challenging"
        ):
            highlights.append("雙盤同頻 · 放慢")
        else:
            highlights.append("雙盤對照")
    else:
        highlights.append("視角分歧")
    return tuple(highlights)


def compose_theme_report(signal: ThemeSignal, ctx: CrossChartContext) -> ThemeReport:
    """Deterministic bilingual theme copy (LLM-ready prompt still rendered)."""
    diverged = signals_diverge(signal.bazi_polarity, signal.ziwei_polarity)
    dm = (ctx.day_master or "日主").strip()
    ming = (ctx.ming_gong_stars or "命宮主星").strip()
    palace = _THEME_PALACES[signal.theme]

    bazi_zh = f"八字看{signal.theme}：{signal.bazi_signal}。"
    ziwei_zh = f"紫微看{signal.theme}：{signal.ziwei_signal}。"
    bazi_en = f"BaZi on {signal.theme}: {signal.bazi_signal}."
    ziwei_en = f"紫微 on {signal.theme}: {signal.ziwei_signal}."

    if diverged:
        unified_zh = (
            f"{dm}與{ming}在「{signal.theme}」上給出不同節奏——"
            f"八字偏{ _polarity_zh(signal.bazi_polarity) }，"
            f"紫微{palace}宮偏{ _polarity_zh(signal.ziwei_polarity) }。"
            f"兩種視角都保留：先聽自己，再選今天要站的那一邊。"
        )
        unified_en = (
            f"{dm} and {ming} diverge on 「{signal.theme}」— "
            f"BaZi leans {_polarity_en(signal.bazi_polarity)}, "
            f"紫微 {palace} leans {_polarity_en(signal.ziwei_polarity)}. "
            f"Keep both lenses; choose which tempo fits today."
        )
    else:
        lean = _polarity_zh(signal.bazi_polarity if signal.bazi_polarity != "neutral" else signal.ziwei_polarity)
        lean_en = _polarity_en(
            signal.bazi_polarity
            if signal.bazi_polarity != "neutral"
            else signal.ziwei_polarity
        )
        unified_zh = (
            f"「{signal.theme}」雙盤同頻偏{lean}："
            f"八字（{signal.bazi_signal}）與紫微{palace}（{signal.ziwei_signal}）"
            f"指向相近的節奏。把它當成地圖，不是判決。"
        )
        unified_en = (
            f"「{signal.theme}」aligns across both charts ({lean_en}): "
            f"BaZi ({signal.bazi_signal}) and 紫微 {palace} ({signal.ziwei_signal}) "
            f"share a similar tempo. A map, not a verdict."
        )

    return ThemeReport(
        theme=signal.theme,
        unified_zh=sanitize_interpretation(unified_zh),
        unified_en=sanitize_interpretation(unified_en),
        diverged=diverged,
        bazi_perspective_zh=sanitize_interpretation(bazi_zh),
        bazi_perspective_en=sanitize_interpretation(bazi_en),
        ziwei_perspective_zh=sanitize_interpretation(ziwei_zh),
        ziwei_perspective_en=sanitize_interpretation(ziwei_en),
        shared_highlights=_shared_highlights(signal, ctx),
        bazi_signal=signal.bazi_signal,
        ziwei_signal=signal.ziwei_signal,
        bazi_polarity=signal.bazi_polarity,
        ziwei_polarity=signal.ziwei_polarity,
    )


def _polarity_zh(p: Polarity) -> str:
    return {"supportive": "順勢", "challenging": "放慢", "neutral": "中性"}[p]


def _polarity_en(p: Polarity) -> str:
    return {
        "supportive": "supportive",
        "challenging": "cautious",
        "neutral": "neutral",
    }[p]


def run_cross_analysis(
    *,
    user_id: UUID,
    ctx: CrossChartContext,
    signals: list[ThemeSignal] | None = None,
    is_premium: bool,
    locale: str = "zh-TW",
) -> CrossAnalysisResult:
    """Generate a premium-gated 雙盤 cross-analysis report."""
    del user_id  # reserved for future audit / usage metering
    if not is_premium:
        raise CrossAnalysisPremiumRequired()

    theme_signals = list(signals) if signals else default_signals(ctx)
    # Ensure all four themes present.
    by_theme = {s.theme: s for s in theme_signals}
    for theme in THEMES:
        if theme not in by_theme:
            by_theme[theme] = default_signals(ctx)[
                THEMES.index(theme)
            ]
    ordered = [by_theme[t] for t in THEMES]

    reports = tuple(compose_theme_report(s, ctx) for s in ordered)
    diverged = tuple(r.theme for r in reports if r.diverged)
    shared_labels = tuple(
        h
        for r in reports
        for h in r.shared_highlights
        if "同頻" in h or "雙盤對照" in h
    )

    # RAG: reuse QA retriever with a dual-theme query.
    question = "雙盤對照 財運 事業 感情 健康"
    chunks = retrieve_for_qa(
        question=question,
        day_master=ctx.day_master,
        shishen=ctx.shishen_summary,
        ming_gong_stars=ctx.ming_gong_stars,
        palace_focus="財帛",
        star_focus=None,
        top_k=4,
    )
    rag_text = format_rag_context(chunks)

    prompt_themes = [
        {
            "theme": s.theme,
            "bazi_signal": s.bazi_signal,
            "ziwei_signal": s.ziwei_signal,
            "bazi_polarity": s.bazi_polarity,
            "ziwei_polarity": s.ziwei_polarity,
        }
        for s in ordered
    ]
    prompt = render_cross_analysis_prompt(
        **ctx.as_prompt_dict(),
        themes=prompt_themes,
        locale=locale,
        rag_context=rag_text,
    )

    # Safety: moderate each unified block; scrub if needed.
    safety_ok = True
    scrubbed: list[ThemeReport] = []
    for r in reports:
        mod = moderate_output(r.unified_zh)
        if not mod.accepted:
            safety_ok = False
            scrubbed.append(
                ThemeReport(
                    theme=r.theme,
                    unified_zh=mod.text,
                    unified_en=sanitize_interpretation(r.unified_en),
                    diverged=r.diverged,
                    bazi_perspective_zh=r.bazi_perspective_zh,
                    bazi_perspective_en=r.bazi_perspective_en,
                    ziwei_perspective_zh=r.ziwei_perspective_zh,
                    ziwei_perspective_en=r.ziwei_perspective_en,
                    shared_highlights=r.shared_highlights,
                    bazi_signal=r.bazi_signal,
                    ziwei_signal=r.ziwei_signal,
                    bazi_polarity=r.bazi_polarity,
                    ziwei_polarity=r.ziwei_polarity,
                )
            )
        else:
            scrubbed.append(r)

    grounded = bool(
        (ctx.day_master or ctx.ming_gong_stars or ctx.dual_identity)
        and any(r.bazi_signal and r.ziwei_signal for r in scrubbed)
    )

    dual = (ctx.dual_identity or "").strip()
    if not dual and ctx.day_master:
        dual = f"{ctx.day_master} · {ctx.ming_gong_stars or '命宮'}"

    return CrossAnalysisResult(
        dual_identity=dual or "雙盤",
        themes=tuple(scrubbed),
        shared_theme_labels=shared_labels,
        diverged_themes=diverged,
        systems_cited=("bazi", "ziwei"),
        rag_chunk_ids=tuple(c.chunk.id for c in chunks),
        safety_passed=safety_ok,
        grounded=grounded,
        prompt=prompt,
    )


__all__ = [
    "THEMES",
    "CrossAnalysisPremiumRequired",
    "CrossAnalysisResult",
    "CrossChartContext",
    "ThemeReport",
    "ThemeSignal",
    "compose_theme_report",
    "default_signals",
    "infer_polarity",
    "run_cross_analysis",
    "signals_diverge",
]
