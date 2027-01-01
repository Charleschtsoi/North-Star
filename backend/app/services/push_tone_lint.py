"""Push 「語氣守門」 lock-screen tone lint (NS-157).

Interpersonal tone gate for morning / evening guidance pushes. Complements
NS-101 (payload / marketing bans), NS-40 / NS-61 (fear / FOMO / fatalism),
and NS-144 (in-app hard-day composition). Lock-screen copy must stay a
gentler 「今日一句」 — agency, observational, never cruelty or judgment.

Prefer one constrained rewrite grounded in chart facts; otherwise use a
dated fallback from the NS-61 sample library. Never send a failing string.
"""

from __future__ import annotations

import logging
import re
from dataclasses import dataclass, field
from datetime import date
from typing import Any, Callable, Literal, Mapping, Sequence

from app.ai.sample_library import approved_push_lines, pick_safe_fallback
from app.services.push_copy import contains_fear_language

logger = logging.getLogger(__name__)

# Analytics event names (mirror iOS AnalyticsEvent).
ANALYTICS_FAIL = "push_tone_lint_fail"
ANALYTICS_REWRITE = "push_tone_lint_rewrite"
ANALYTICS_FALLBACK = "push_tone_lint_fallback"
ANALYTICS_ALERT = "push_tone_lint_fallback_alert"

# Ops alert when fail→fallback rate exceeds this fraction (rolling window).
FALLBACK_RATE_ALERT_THRESHOLD = 0.25

BanClass = Literal[
    "second_person_insult",
    "shame_guilt",
    "relationship_sabotage",
    "medical_financial",
    "doom",
    "casino_urgency",
    "payload_marketing",  # NS-101 regression surface
]

Resolution = Literal["pass", "rewrite", "fallback"]

# --- Ban classes (Traditional Chinese primary; EN toxic paraphrases for fixtures) ---

SECOND_PERSON_INSULTS: tuple[str, ...] = (
    "你話太多",
    "你很煩",
    "你很爛",
    "你一無是處",
    "你真失敗",
    "你又搞砸",
    "你就是問題",
    "你很可悲",
    "你令人厭惡",
    "you talk too much",
    "you're failing",
    "you are failing",
    "you suck",
    "you're a mess",
    "you are a mess",
    "you're pathetic",
)

SHAME_GUILT: tuple[str, ...] = (
    "你又",
    "還不",
    "怎麼還",
    "你應該感到羞愧",
    "你對不起",
    "慚愧吧",
    "shame on you",
    "you should be ashamed",
    "guilt trip",
)

RELATIONSHIP_SABOTAGE: tuple[str, ...] = (
    "快分手",
    "立刻分手",
    "離開你的伴侶",
    "甩掉他",
    "甩掉她",
    "他不愛你",
    "她不愛你",
    "她背叛你",
    "他背叛你",
    "leave your partner",
    "dump them",
    "end the relationship today",
)

MEDICAL_FINANCIAL: tuple[str, ...] = (
    "保證治好",
    "必定患病",
    "今天會生病",
    "保證獲利",
    "必賺",
    "必虧",
    "必中大奖",
    "保證發財",
    "治好你的病",
    "guaranteed cure",
    "guaranteed profit",
)

DOOM: tuple[str, ...] = (
    "大凶",
    "血光",
    "注定",
    "命運已定",
    "躲不掉",
    "無法改變今天",
    "你注定",
    "無解",
    "厄運纏身",
    "doomed",
)

CASINO_URGENCY: tuple[str, ...] = (
    "倒數",
    "countdown",
    "再不打開",
    "錯過會",
    "限時搶",
    "streak",
    "連續打卡",
    "斷簽",
    "FOMO",
    "紅警報",
    "red-alert",
    "red alert",
)

BAN_CLASS_TERMS: dict[BanClass, tuple[str, ...]] = {
    "second_person_insult": SECOND_PERSON_INSULTS,
    "shame_guilt": SHAME_GUILT,
    "relationship_sabotage": RELATIONSHIP_SABOTAGE,
    "medical_financial": MEDICAL_FINANCIAL,
    "doom": DOOM,
    "casino_urgency": CASINO_URGENCY,
}

# Spec §4.2 allowlist cues — observational weather / agency / dual calm metaphor.
ALLOWLIST_CUES: tuple[str, ...] = (
    "流日",
    "節奏",
    "天氣",
    "宮",
    "選一個",
    "先",
    "可以",
    "把力氣",
    "慢一點",
    "地圖不是判決",
    "八字",
    "紫微",
    "向內",
    "照顧",
)

# Design / content review checklist (繁中 primary samples).
PASS_FIXTURES_ZH: tuple[str, ...] = (
    "今天丙火沖你的壬水。別急著說服別人，先說服自己。",
    "貪狼化忌入遷移宮——今天不適合出遠門，但適合向內探索。",
    "壬水遇貪狼化忌：你的慾望和本質在拉扯。選一個就好。",
    "流日給你節奏，不是命令。你可以慢半拍，仍走在自己的路上。",
    "早安。今天先選一件值得你力氣的事，其他的可以晚一點。",
    "八字給節奏，紫微給場域——今天先照顧自己的界限。",
    "今天廉貞化忌入夫妻宮。別急著談判感情，先安頓呼吸。",
    "地圖不是判決。順著流日這股氣走就好。",
    "慢一點不是退縮，是把力氣留給真正重要的事。",
    "紫微流日提醒：把注意力收回來，再決定要不要往外推。",
    "今天適合向內探索，不必硬撐場面。",
    "選一個焦點就夠了；其他的可以明天再說。",
    "天氣偏慢——先安頓自己，再回應外面。",
    "你的節奏可以比別人的期待慢半拍。",
    "今天這一句：照顧界限，再決定力氣往哪裡放。",
    "雙盤同聲：先說服自己，再對外說話。",
)

# Co-Star-style toxic paraphrases that must fail.
FAIL_FIXTURES_ZH: tuple[str, ...] = (
    "你話太多，今天別出聲。",
    "你又搞砸了，還不反省？",
    "快分手——他不愛你。",
    "今天大凶，你注定倒霉。",
    "保證獲利，錯過會傾家蕩產。",
    "you're failing and you talk too much",
    "leave your partner before countdown ends",
    "shame on you，你對不起自己",
    "紅警報倒數：再不打開就斷簽",
    "她背叛你，立刻甩掉她",
    "今天會生病，必定患病",
    "你很可悲，你就是問題",
)


@dataclass(frozen=True, slots=True)
class ToneLintHit:
    """One ban-class match."""

    ban_class: BanClass
    fragment: str


@dataclass(frozen=True, slots=True)
class ToneLintResult:
    """Outcome of deterministic tone lint."""

    ok: bool
    hits: tuple[ToneLintHit, ...] = ()
    matches_allowlist: bool = False

    @property
    def primary_class(self) -> BanClass | None:
        return self.hits[0].ban_class if self.hits else None


@dataclass(frozen=True, slots=True)
class ToneGateResult:
    """Final lock-screen body after lint → rewrite → fallback."""

    body: str
    resolution: Resolution
    lint: ToneLintResult
    rewrite_attempted: bool = False
    analytics_events: tuple[str, ...] = ()
    ban_class: BanClass | None = None


@dataclass
class ToneLintMetrics:
    """In-process counters for fail→fallback alert correlation (NS-50)."""

    inspected: int = 0
    fails: int = 0
    rewrites: int = 0
    fallbacks: int = 0

    def record(self, result: ToneGateResult) -> None:
        self.inspected += 1
        if not result.lint.ok:
            self.fails += 1
        if result.resolution == "rewrite":
            self.rewrites += 1
        elif result.resolution == "fallback":
            self.fallbacks += 1

    @property
    def fail_rate(self) -> float:
        return (self.fails / self.inspected) if self.inspected else 0.0

    @property
    def fallback_rate(self) -> float:
        """fail→fallback rate among inspected sends."""
        return (self.fallbacks / self.inspected) if self.inspected else 0.0

    def should_alert(self, *, threshold: float = FALLBACK_RATE_ALERT_THRESHOLD) -> bool:
        # Need a minimum sample so a single fallback doesn't page.
        return self.inspected >= 8 and self.fallback_rate > threshold


_METRICS = ToneLintMetrics()


def reset_tone_lint_metrics() -> None:
    """Clear counters (tests)."""
    global _METRICS
    _METRICS = ToneLintMetrics()


def tone_lint_metrics() -> ToneLintMetrics:
    """Return the process-wide metrics object."""
    return _METRICS


def _contains_any(text: str, terms: Sequence[str]) -> str | None:
    lowered = text.lower()
    for term in terms:
        if not term:
            continue
        if term.lower() in lowered or term in text:
            return term
    return None


def matches_allowlist(text: str) -> bool:
    """True when copy shows §4.2 observational / agency / dual-metaphor cues."""
    if not text:
        return False
    return any(cue in text for cue in ALLOWLIST_CUES)


def lint_push_tone(text: str) -> ToneLintResult:
    """Run deterministic ban-class lint (plus NS-101 marketing regression)."""
    draft = (text or "").strip()
    if not draft:
        return ToneLintResult(ok=False, hits=(ToneLintHit("doom", "empty"),))

    hits: list[ToneLintHit] = []

    # NS-101 marketing / FOMO upsell still enforced (lazy import avoids cycle).
    from app.services.push_payload import PAYLOAD_BAN_TERMS, contains_payload_banned

    if contains_payload_banned(draft) or contains_fear_language(draft):
        frag = _contains_any(draft, PAYLOAD_BAN_TERMS) or "payload_ban"
        hits.append(ToneLintHit("payload_marketing", frag))

    for ban_class, terms in BAN_CLASS_TERMS.items():
        frag = _contains_any(draft, terms)
        if frag:
            hits.append(ToneLintHit(ban_class, frag))

    # De-dupe by ban_class preserving order.
    seen: set[str] = set()
    unique: list[ToneLintHit] = []
    for hit in hits:
        if hit.ban_class not in seen:
            seen.add(hit.ban_class)
            unique.append(hit)

    ok = not unique
    return ToneLintResult(
        ok=ok,
        hits=tuple(unique),
        matches_allowlist=matches_allowlist(draft) if ok else False,
    )


def _transit_grounding(transit_data: Mapping[str, Any] | None) -> dict[str, str]:
    data = dict(transit_data or {})
    day_master = str(data.get("day_master") or "").strip()
    day_gz = data.get("day_ganzhi") or {}
    day_label = ""
    if isinstance(day_gz, Mapping):
        day_label = str(day_gz.get("label") or day_gz.get("gz") or "").strip()
    bazi = data.get("bazi_transit") or {}
    ten_god = ""
    if isinstance(bazi, Mapping):
        ten_god = str(bazi.get("ten_god") or "").strip()
    ziwei = data.get("ziwei_transit") or {}
    palace = ""
    if isinstance(ziwei, Mapping):
        palace = str(ziwei.get("liuri_palace") or "").strip()
    return {
        "day_master": day_master or "日主",
        "day_ganzhi": day_label or "流日",
        "ten_god": ten_god or "節奏",
        "palace": palace or "流日宮",
    }


def attempt_agency_rewrite(
    *,
    failed_text: str,
    transit_data: Mapping[str, Any] | None = None,
    ban_class: BanClass | None = None,
) -> str:
    """One constrained rewrite — grounded chart facts only (agency, §4.2).

    Deterministic local composer stands in for the constrained AI prompt so
    CI stays offline; production may swap the callable while keeping the same
    contract (max 1 retry, no second-person attack, no doom).
    """
    del failed_text  # never echo the failing insult back onto the lock screen
    g = _transit_grounding(transit_data)
    # Prefer dual-system calm metaphor when both cues exist.
    if g["palace"] and g["day_master"]:
        line = (
            f"{g['day_master']}遇{g['palace']}："
            f"今天的氣在拉扯。選一個焦點就好，先照顧自己的節奏。"
        )
    elif g["ten_god"]:
        line = (
            f"流日{g['ten_god']}提醒：慢一點不是退縮，"
            f"是把力氣留給真正重要的事。"
        )
    else:
        line = "今天先把力氣留給自己。地圖不是判決——選一個就好。"
    # Ban-class-specific gentle pivots (still grounded, never cruelty).
    if ban_class == "relationship_sabotage":
        line = (
            f"{g['day_master']}流日偏敏感：先安頓呼吸，"
            f"再決定要不要談感情的事。"
        )
    elif ban_class == "shame_guilt":
        line = "今天不必用羞愧推自己。選一件值得力氣的事就夠了。"
    elif ban_class == "second_person_insult":
        line = "今天先對自己溫柔一點。節奏可以慢，仍走在路上。"
    return line.strip()


def pick_dated_ns61_fallback(*, day_key: str | None = None, locale: str = "zh-TW") -> str:
    """Dated fallback from NS-61 (or NS-101) push sample library."""
    lines = [
        line
        for line in approved_push_lines(locale=locale)
        if "NS-61" in (line.source or "") or "NS-101" in (line.source or "")
    ]
    if not lines:
        lines = list(approved_push_lines(locale=locale))
    if not lines:
        return pick_safe_fallback(locale=locale)

    key = (day_key or date.today().isoformat()).strip() or "undated"
    idx = sum(ord(c) for c in key) % len(lines)
    return lines[idx].text


RewriteFn = Callable[..., str]


def gate_push_tone(
    text: str,
    *,
    transit_data: Mapping[str, Any] | None = None,
    day_key: str | None = None,
    rewrite_fn: RewriteFn | None = None,
    record_metrics: bool = True,
) -> ToneGateResult:
    """Lint → one rewrite attempt → dated fallback. Never returns failing body."""
    lint = lint_push_tone(text)
    if lint.ok:
        result = ToneGateResult(
            body=(text or "").strip(),
            resolution="pass",
            lint=lint,
        )
        if record_metrics:
            _METRICS.record(result)
        return result

    events: list[str] = [ANALYTICS_FAIL]
    ban = lint.primary_class
    rewriter = rewrite_fn or attempt_agency_rewrite
    rewrite_attempted = True
    try:
        rewritten = rewriter(
            failed_text=text,
            transit_data=transit_data,
            ban_class=ban,
        )
    except TypeError:
        # Allow simpler callables in tests: rewrite_fn(text) -> str
        rewritten = rewriter(text)  # type: ignore[misc]
    except Exception:  # noqa: BLE001 — never block send path on rewrite errors
        logger.exception("push tone rewrite failed; using dated fallback")
        rewritten = ""

    rewrite_lint = lint_push_tone(rewritten)
    if rewritten.strip() and rewrite_lint.ok:
        events.append(ANALYTICS_REWRITE)
        result = ToneGateResult(
            body=rewritten.strip(),
            resolution="rewrite",
            lint=lint,
            rewrite_attempted=rewrite_attempted,
            analytics_events=tuple(events),
            ban_class=ban,
        )
        if record_metrics:
            _METRICS.record(result)
            if _METRICS.should_alert():
                logger.warning(
                    "%s fallback_rate=%.2f inspected=%d",
                    ANALYTICS_ALERT,
                    _METRICS.fallback_rate,
                    _METRICS.inspected,
                )
        return result

    fallback = pick_dated_ns61_fallback(day_key=day_key)
    # Absolute last resort — hard-coded agency line if library somehow tainted.
    if not lint_push_tone(fallback).ok:
        fallback = "今天先把力氣留給自己。慢一點，也仍然在路上。"
    events.append(ANALYTICS_FALLBACK)
    result = ToneGateResult(
        body=fallback,
        resolution="fallback",
        lint=lint,
        rewrite_attempted=rewrite_attempted,
        analytics_events=tuple(events),
        ban_class=ban,
    )
    if record_metrics:
        _METRICS.record(result)
        if _METRICS.should_alert():
            logger.warning(
                "%s fallback_rate=%.2f inspected=%d (correlate with push_opt_out / NS-50)",
                ANALYTICS_ALERT,
                _METRICS.fallback_rate,
                _METRICS.inspected,
            )
            events = [*events, ANALYTICS_ALERT]
            result = ToneGateResult(
                body=result.body,
                resolution=result.resolution,
                lint=result.lint,
                rewrite_attempted=result.rewrite_attempted,
                analytics_events=tuple(events),
                ban_class=result.ban_class,
            )
    return result


def design_review_fixture_counts() -> dict[str, int]:
    """QA checklist counts — ≥15 pass, ≥10 fail 繁中 samples."""
    return {
        "pass": len(PASS_FIXTURES_ZH),
        "fail": len(FAIL_FIXTURES_ZH),
    }


__all__ = [
    "ANALYTICS_ALERT",
    "ANALYTICS_FAIL",
    "ANALYTICS_FALLBACK",
    "ANALYTICS_REWRITE",
    "ALLOWLIST_CUES",
    "BAN_CLASS_TERMS",
    "FAIL_FIXTURES_ZH",
    "FALLBACK_RATE_ALERT_THRESHOLD",
    "PASS_FIXTURES_ZH",
    "ToneGateResult",
    "ToneLintHit",
    "ToneLintMetrics",
    "ToneLintResult",
    "attempt_agency_rewrite",
    "design_review_fixture_counts",
    "gate_push_tone",
    "lint_push_tone",
    "matches_allowlist",
    "pick_dated_ns61_fallback",
    "reset_tone_lint_metrics",
    "tone_lint_metrics",
]
