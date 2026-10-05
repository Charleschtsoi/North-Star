"""ZWDS LLM Domain Strategy Agent — defensive domain strategist (NS-58).

Translates deterministic ``chart_json.ziwei`` palace / alert / time-layer JSON
into palace-specific defensive and offensive maneuvers for SwiftUI cards.

Trust boundary (Product Spec / Jordan Matrix of Domains brief):
- Engine owns truth (palace indices, star IDs, 大限 windows, severity tags).
- This agent owns strategy language only — it **never** recomputes star placements.
- Shares the NS-40 safety moderation layer (no death / illness / fear language).
- Keep palace specificity — never collapse into Bazi elemental tips.

Role key: ``defensive_domain_strategist`` (sibling of Bazi load balancer NS-55).
"""

from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any, Literal, Mapping, Sequence

from app.ai.safety import is_unsafe, moderate_output, sanitize_interpretation

AGENT_ROLE = "defensive_domain_strategist"

ManeuverKind = Literal["defensive", "offensive"]
Severity = Literal["high", "medium", "low"]

# ---------------------------------------------------------------------------
# System prompt — LLM-ready; also asserted in unit tests
# ---------------------------------------------------------------------------

SYSTEM_PROMPT = """\
You are NorthStar (北辰), agent role: defensive_domain_strategist.

Input is a deterministic chart_json.ziwei payload from the engine
(palaces, stars, alerts, time_layers). You TRANSLATE localized domain
vulnerabilities into concrete defensive/offensive maneuvers. You do NOT
recompute placements.

HARD RULES:
- NEVER recompute star placements, palace indices, 大限 windows, or brightness.
- NEVER invent stars that are not present in the JSON.
- NEVER collapse palace-specific alerts into 八字 / five-element advice.
- Trust alerts and malefics_by_domain exactly as given (e.g. 地劫 in Career).
- Keep advice palace-specific — name the palace / domain in every card.
- Tone: modern, slightly philosophical — not fortune-teller clichés.
- Safety: NEVER predict death, serious illness, or use fear-based language.
- Primary language: Traditional Chinese (zh-TW); English secondary.
- Use contrast_with_bazi when provided to keep dual-core copy distinct.

Output JSON schema for SwiftUI cards:
{
  "cards": [
    {
      "palace": string,
      "palace_en": string,
      "severity": "high"|"medium"|"low",
      "actions": [
        {"kind": "defensive"|"offensive", "label": string, "detail": string}
      ]
    }
  ],
  "disclaimers": [string, ...]
}
"""

DISCLAIMERS_ZH: tuple[str, ...] = (
    "此策略依引擎輸出的宮位／煞曜警報翻譯而成，並非重新安星。",
    "地圖不是判決——把動作當節奏提示，而非命運保證。",
)

DISCLAIMERS_EN: tuple[str, ...] = (
    "These maneuvers translate engine palace alerts; star placements were not recomputed.",
    "Treat this as a tempo map, not a verdict or guarantee.",
)

# Maneuver libraries keyed by (star_zh, domain_en_key-ish).
# Default fallbacks cover any alert malefic × palace pair.

_DEFENSIVE_BY_STAR: dict[str, tuple[str, str]] = {
    "地劫": (
        "延後高風險創業／募資節奏；先把現金流與股權結構鎖進可審核的框架。",
        "Delay high-risk startup / raise timing; lock cashflow and equity into auditable structure.",
    ),
    "地空": (
        "暫停依賴「模糊願景」的大賭注；先把交付邊界寫清楚再擴張。",
        "Pause bets that lean on fuzzy vision; write delivery boundaries before expanding.",
    ),
    "擎羊": (
        "降低硬碰硬衝突；改用流程與書面共識承接尖銳壓力。",
        "Reduce head-on collision; route sharp pressure through process and written consensus.",
    ),
    "陀羅": (
        "別讓拖延堆成危機；設短週期檢查點，一次只解一個結。",
        "Don't let delay compound into crisis; set short checkpoints and untie one knot at a time.",
    ),
    "火星": (
        "避免衝動承諾；重大決策隔夜再簽，讓熱度先散。",
        "Avoid impulsive commitments; sleep on major decisions so the heat can settle.",
    ),
    "鈴星": (
        "減少公開對峙與高調宣告；改以小範圍試點驗證。",
        "Reduce public confrontation and loud announcements; validate with a small pilot first.",
    ),
}

_OFFENSIVE_BY_STAR: dict[str, tuple[str, str]] = {
    "地劫": (
        "改走高結構企業／職涯路徑——清楚職級、治理與薪酬穩定，讓波動打在流程上。",
        "Route into highly structured corporate work — clear rank, governance, payroll — so volatility hits process, not your runway.",
    ),
    "地空": (
        "把野心放進有邊界的內部專案或明確 KPI 的試驗場，而不是無底洞願景。",
        "Park ambition inside bounded internal ventures or KPI-clear experiments — not bottomless visions.",
    ),
    "擎羊": (
        "用可衡量的里程碑主動推進；把鋒芒轉成可交付的切口。",
        "Advance with measurable milestones; turn edge into a deliverable cut.",
    ),
    "陀羅": (
        "主動拆解卡住的合約／職責；一次解鎖一個阻塞點。",
        "Proactively untangle stuck contracts or roles — unlock one blocker at a time.",
    ),
    "火星": (
        "把熱度導向短衝刺交付；完成一件可見成果再擴散。",
        "Channel heat into a short delivery sprint — finish one visible win before spreading.",
    ),
    "鈴星": (
        "在小圈層先建立聲量與同盟，再決定是否放大公開戰線。",
        "Build signal and allies in a small circle before widening the public front.",
    ),
}

_CAREER_DEFENSIVE_EXTRA: tuple[str, str] = (
    "事業宮壓力期間，優先保全個人跑道與合規邊界，而非加速擴張。",
    "While Career is under pressure, protect personal runway and compliance edges over accelerating expansion.",
)

_CAREER_OFFENSIVE_EXTRA: tuple[str, str] = (
    "在組織內部練兵與累積網絡；等這段大限事業宮天氣過去，再重啟高風險創業簡報。",
    "Build skill and network inside the machine; restart the high-risk venture brief when this Career-palace weather passes.",
)


@dataclass(frozen=True, slots=True)
class StrategyAction:
    """One defensive or offensive maneuver for a SwiftUI card."""

    kind: ManeuverKind
    label: str
    detail: str
    label_en: str = ""
    detail_en: str = ""

    def to_dict(self) -> dict[str, Any]:
        return {
            "kind": self.kind,
            "label": self.label,
            "detail": self.detail,
            "label_en": self.label_en,
            "detail_en": self.detail_en,
        }


@dataclass(frozen=True, slots=True)
class StrategyCard:
    """SwiftUI strategy card keyed by palace + severity."""

    palace: str
    palace_en: str
    severity: Severity
    actions: tuple[StrategyAction, ...]
    star: str = ""
    star_en: str = ""
    layer: str = ""
    domain: str = ""

    def to_dict(self) -> dict[str, Any]:
        return {
            "palace": self.palace,
            "palace_en": self.palace_en,
            "severity": self.severity,
            "actions": [action.to_dict() for action in self.actions],
            "star": self.star,
            "star_en": self.star_en,
            "layer": self.layer,
            "domain": self.domain,
        }


@dataclass(frozen=True, slots=True)
class DomainStrategyResult:
    """SwiftUI-ready ZWDS domain strategy payload."""

    cards: tuple[StrategyCard, ...]
    disclaimers: tuple[str, ...]
    role: str = AGENT_ROLE
    safety_passed: bool = True
    prompt: str = ""
    title: str = ""
    title_en: str = ""
    locale: str = "zh-TW"
    alerts: tuple[dict[str, Any], ...] = field(default_factory=tuple)

    def to_dict(self) -> dict[str, Any]:
        return {
            "title": self.title,
            "title_en": self.title_en,
            "cards": [card.to_dict() for card in self.cards],
            "disclaimers": list(self.disclaimers),
            "role": self.role,
            "safety_passed": self.safety_passed,
            "locale": self.locale,
            "alerts": list(self.alerts),
            "prompt": self.prompt,
        }

    def as_swiftui_payload(self) -> dict[str, Any]:
        """Minimal keys for SwiftUI decoding: cards with palace/severity/actions[]."""
        return {
            "cards": [
                {
                    "palace": card.palace,
                    "palace_en": card.palace_en,
                    "severity": card.severity,
                    "actions": [
                        {
                            "kind": action.kind,
                            "label": action.label,
                            "detail": action.detail,
                        }
                        for action in card.actions
                    ],
                }
                for card in self.cards
            ],
            "disclaimers": list(self.disclaimers),
        }


# ---------------------------------------------------------------------------
# Jordan Career / 地劫 eval fixture (product narrative mock — NS-58 AC)
# ---------------------------------------------------------------------------

JORDAN_CAREER_DIJIE_FIXTURE: dict[str, Any] = {
    "version": 1,
    "request_id": "jordan-daxian-career-alert",
    "user": {
        "display_name": "Jordan",
        "locale": "en",
        "birth": {
            "civil_timezone": "Asia/Singapore",
            "civil_datetime": "1988-11-03T09:40:00+08:00",
            "birth_city": "Singapore",
            "birth_lat": 1.352100,
            "birth_lng": 103.819800,
            "true_solar_datetime": "1988-11-03T09:18:00+08:00",
            "lunar": {
                "year": 1988,
                "month": 9,
                "day": 24,
                "is_leap": False,
                "label": "農曆1988年九月廿四",
                "source": "backend/engine/calendar/lunar.py",
            },
            "shichen": "巳",
        },
        "gender": "female",
    },
    "identity": {
        "ming_gong_position": 2,
        "ming_gong_stars": ["天機", "太陰"],
        "zi_wei_position": 8,
        "summary": "天機太陰 · 大限事業見地劫",
    },
    "ziwei": {
        "calendar": "lunar_shichen",
        "sihua_school": "zhongzhou",
        "wuxing_ju": {"name": "木三局", "number": 3},
        "palaces": [
            {
                "index": 8,
                "name": "事業",
                "name_en": "Career",
                "domain": "career_public_work",
                "is_focus_daxian": True,
                "stars": [
                    {
                        "id": "wu_qu",
                        "name": "武曲",
                        "class": "major",
                        "brightness": "得",
                    },
                    {
                        "id": "di_jie",
                        "name": "地劫",
                        "class": "malefic",
                        "brightness": None,
                        "tags": [
                            "wealth_breaking",
                            "structure_rupture",
                            "volatility",
                        ],
                    },
                ],
                "sihua": {
                    "natal": [],
                    "daxian": [{"star": "廉貞", "transform": "忌"}],
                },
            }
        ],
        "major_stars": [],
        "auxiliary_stars": [],
        "brightness": {},
        "time_layers": {
            "natal": {"active": True},
            "daxian": {
                "active": True,
                "label": "大限",
                "start_age": 36,
                "end_age": 45,
                "palace_index": 8,
                "palace_name": "事業",
            },
            "liunian": {"year": 2026, "palace_index": 5},
        },
        "alerts": [
            {
                "severity": "high",
                "type": "domain_volatility",
                "palace": "事業",
                "palace_en": "Career",
                "star": "地劫",
                "star_en": "Di Jie",
                "layer": "daxian",
                "summary": (
                    "Wealth-breaking malefic enters Career palace "
                    "in new 10-year cycle"
                ),
                "interpretation_hint": (
                    "localized_career_vulnerability_not_global_imbalance"
                ),
            }
        ],
        "malefics_by_domain": {
            "career_public_work": [
                {
                    "id": "di_jie",
                    "name": "地劫",
                    "class": "malefic",
                    "tags": [
                        "wealth_breaking",
                        "structure_rupture",
                        "volatility",
                    ],
                }
            ]
        },
    },
    "contrast_with_bazi": {
        "bazi_view": "elemental_load_balancing",
        "ziwei_view": "domain_matrix_forecasting",
        "note": (
            "Do not collapse this alert into five-element advice; "
            "keep palace specificity."
        ),
    },
    "llm_brief": {
        "role": "defensive_domain_strategist",
        "tone": "modern_philosophical_not_fortuneteller",
        "do_not": [
            "predict_death",
            "fear_language",
            "recompute_star_placements",
            "give_only_elemental_advice",
        ],
        "ask": (
            "Jordan plans a high-risk startup venture. Given 地劫 in Career "
            "for this 大限, recommend a defensive pivot: delay venture timing "
            "and route career toward structured corporate environments. "
            "Be specific to the Career palace."
        ),
    },
}


def build_system_prompt() -> str:
    """Return the domain-strategist system prompt (forbids star recomputation)."""
    return SYSTEM_PROMPT


def extract_ziwei_payload(chart_or_ziwei: Mapping[str, Any]) -> dict[str, Any]:
    """Accept either full chart wrapper or the ``ziwei`` subtree."""
    if not chart_or_ziwei:
        raise ValueError("ziwei_json_required")
    if "ziwei" in chart_or_ziwei and isinstance(chart_or_ziwei["ziwei"], Mapping):
        return dict(chart_or_ziwei["ziwei"])
    # Direct ziwei subtree (has palaces / alerts / time_layers)
    if any(k in chart_or_ziwei for k in ("palaces", "alerts", "time_layers")):
        return dict(chart_or_ziwei)
    raise ValueError("ziwei_json_required")


def _normalize_severity(raw: Any) -> Severity:
    text = str(raw or "medium").strip().lower()
    if text in {"high", "medium", "low"}:
        return text  # type: ignore[return-value]
    if text in {"critical", "severe"}:
        return "high"
    return "medium"


def _extract_alerts(ziwei: Mapping[str, Any]) -> list[dict[str, Any]]:
    """Collect alerts from explicit ``alerts`` and ``malefics_by_domain``."""
    alerts: list[dict[str, Any]] = []
    raw_alerts = ziwei.get("alerts")
    if isinstance(raw_alerts, Sequence) and not isinstance(raw_alerts, (str, bytes)):
        for item in raw_alerts:
            if isinstance(item, Mapping):
                alerts.append(dict(item))

    if alerts:
        return alerts

    # Fallback: synthesize from malefics_by_domain (NS-57 feed)
    by_domain = ziwei.get("malefics_by_domain")
    if not isinstance(by_domain, Mapping):
        return []

    domain_to_palace = {
        "career_public_work": ("事業", "Career"),
        "self_destiny": ("命宮", "Life"),
        "wealth_cashflow": ("財帛", "Wealth"),
        "body_stress": ("疾厄", "Health"),
        "partnership_intimacy": ("夫妻", "Spouse"),
        "peers_siblings": ("兄弟", "Siblings"),
        "creativity_output": ("子女", "Children"),
        "movement_external": ("遷移", "Travel"),
        "network_teams": ("交友", "Network"),
        "home_stability": ("田宅", "Property"),
        "inner_bandwidth": ("福德", "Fortune"),
        "mentors_authority": ("父母", "Parents"),
    }

    for domain, stars in by_domain.items():
        if not isinstance(stars, Sequence):
            continue
        palace_zh, palace_en = domain_to_palace.get(
            str(domain), (str(domain), str(domain))
        )
        for star in stars:
            if not isinstance(star, Mapping):
                continue
            name = str(star.get("name") or star.get("id") or "").strip()
            if not name:
                continue
            alerts.append(
                {
                    "severity": "high",
                    "type": "domain_volatility",
                    "palace": palace_zh,
                    "palace_en": palace_en,
                    "star": name,
                    "star_en": str(star.get("id") or name),
                    "layer": "natal",
                    "domain": str(domain),
                    "summary": f"{name} in {palace_en}",
                }
            )
    return alerts


def build_user_prompt(
    chart_or_ziwei: Mapping[str, Any],
    *,
    locale: str = "zh-TW",
) -> str:
    """Build the user message that injects engine JSON without inviting recompute."""
    ziwei = extract_ziwei_payload(chart_or_ziwei)
    alerts = _extract_alerts(ziwei)
    time_layers = ziwei.get("time_layers") or {}
    contrast = {}
    if isinstance(chart_or_ziwei, Mapping):
        contrast = chart_or_ziwei.get("contrast_with_bazi") or {}
    brief = {}
    if isinstance(chart_or_ziwei, Mapping):
        brief = chart_or_ziwei.get("llm_brief") or {}

    return (
        f"locale={locale}\n"
        f"role={AGENT_ROLE}\n"
        f"alerts={alerts}\n"
        f"time_layers={time_layers}\n"
        f"contrast_with_bazi={contrast}\n"
        f"llm_brief={brief}\n"
        "INSTRUCTION: Translate alerts into palace-specific defensive and "
        "offensive maneuvers. Do not recompute star placements. Do not give "
        "only elemental / 八字 advice.\n"
        f"ziwei_json={dict(ziwei)}\n"
    )


def render_domain_strategy_prompt(
    chart_or_ziwei: Mapping[str, Any],
    *,
    locale: str = "zh-TW",
) -> str:
    """Full prompt = system + user (LLM-ready)."""
    return (
        f"{build_system_prompt()}\n---\n"
        f"{build_user_prompt(chart_or_ziwei, locale=locale)}"
    )


def _palace_labels(alert: Mapping[str, Any]) -> tuple[str, str]:
    palace = str(alert.get("palace") or "").strip() or "未知宮"
    palace_en = str(alert.get("palace_en") or "").strip()
    if not palace_en:
        # Common Traditional Chinese palace → English
        mapping = {
            "事業": "Career",
            "官祿": "Career",
            "命宮": "Life",
            "財帛": "Wealth",
            "疾厄": "Health",
            "夫妻": "Spouse",
            "遷移": "Travel",
            "福德": "Fortune",
        }
        palace_en = mapping.get(palace, palace)
    return palace, palace_en


def _compose_actions_for_alert(
    alert: Mapping[str, Any],
    *,
    locale: str,
) -> list[StrategyAction]:
    """Deterministic composer: map star + palace → defensive + offensive actions."""
    zh_primary = not locale.lower().startswith("en")
    star = str(alert.get("star") or "").strip()
    palace, palace_en = _palace_labels(alert)
    is_career = palace in {"事業", "官祿"} or palace_en.lower() == "career"

    def_zh, def_en = _DEFENSIVE_BY_STAR.get(
        star,
        (
            f"在{palace}降低不可逆承諾；先穩住既有節奏再擴張。",
            f"Reduce irreversible commitments in {palace_en}; stabilize cadence before expanding.",
        ),
    )
    off_zh, off_en = _OFFENSIVE_BY_STAR.get(
        star,
        (
            f"把{palace}的動能導向有邊界的小勝利，累積可驗證的進展。",
            f"Channel {palace_en} momentum into bounded wins with verifiable progress.",
        ),
    )

    # Jordan Career / 地劫 extras from product brief
    if is_career and star == "地劫":
        extra_def_zh, extra_def_en = _CAREER_DEFENSIVE_EXTRA
        extra_off_zh, extra_off_en = _CAREER_OFFENSIVE_EXTRA
        def_zh = f"{def_zh} {extra_def_zh}"
        def_en = f"{def_en} {extra_def_en}"
        off_zh = f"{off_zh} {extra_off_zh}"
        off_en = f"{off_en} {extra_off_en}"

    def_label_zh = f"守勢・{palace}"
    def_label_en = f"Defensive · {palace_en}"
    off_label_zh = f"攻勢・{palace}"
    off_label_en = f"Offensive · {palace_en}"

    return [
        StrategyAction(
            kind="defensive",
            label=def_label_en if not zh_primary else def_label_zh,
            detail=def_en if not zh_primary else def_zh,
            label_en=def_label_en,
            detail_en=def_en,
        ),
        StrategyAction(
            kind="offensive",
            label=off_label_en if not zh_primary else off_label_zh,
            detail=off_en if not zh_primary else off_zh,
            label_en=off_label_en,
            detail_en=off_en,
        ),
    ]


def _compose_cards(
    alerts: Sequence[Mapping[str, Any]],
    *,
    locale: str,
) -> list[StrategyCard]:
    cards: list[StrategyCard] = []
    for alert in alerts:
        palace, palace_en = _palace_labels(alert)
        actions = _compose_actions_for_alert(alert, locale=locale)
        cards.append(
            StrategyCard(
                palace=palace,
                palace_en=palace_en,
                severity=_normalize_severity(alert.get("severity")),
                actions=tuple(actions),
                star=str(alert.get("star") or ""),
                star_en=str(alert.get("star_en") or ""),
                layer=str(alert.get("layer") or ""),
                domain=str(alert.get("domain") or ""),
            )
        )
    return cards


def _compose_title(
    cards: Sequence[StrategyCard],
    *,
    locale: str,
) -> tuple[str, str]:
    if not cards:
        title_zh = "紫微領域策略：暫無高優先警報"
        title_en = "ZWDS domain strategy: no high-priority alerts"
    else:
        focus = cards[0]
        star = focus.star or "煞曜"
        title_zh = f"{focus.palace}・{star}：領域防守策略"
        title_en = f"{focus.palace_en} · {focus.star_en or star}: domain defensive strategy"
    if locale.lower().startswith("en"):
        return title_en, title_en
    return title_zh, title_en


def _sanitize_result_text(
    result: DomainStrategyResult,
    *,
    locale: str,
) -> DomainStrategyResult:
    """Run NS-40 safety moderation across title + card copy."""
    chunks = [result.title, *result.disclaimers]
    for card in result.cards:
        chunks.extend([card.palace, card.palace_en])
        for action in card.actions:
            chunks.extend(
                [action.label, action.detail, action.label_en, action.detail_en]
            )
    blob = " ".join(c for c in chunks if c)
    moderation = moderate_output(blob, locale=locale)
    if moderation.accepted and not is_unsafe(blob):
        return result

    safe_cards: list[StrategyCard] = []
    for card in result.cards:
        safe_actions = [
            StrategyAction(
                kind=action.kind,
                label=sanitize_interpretation(action.label, locale=locale),
                detail=sanitize_interpretation(action.detail, locale=locale),
                label_en=sanitize_interpretation(
                    action.label_en or action.label, locale="en"
                ),
                detail_en=sanitize_interpretation(
                    action.detail_en or action.detail, locale="en"
                ),
            )
            for action in card.actions
        ]
        safe_cards.append(
            StrategyCard(
                palace=card.palace,
                palace_en=card.palace_en,
                severity=card.severity,
                actions=tuple(safe_actions),
                star=card.star,
                star_en=card.star_en,
                layer=card.layer,
                domain=card.domain,
            )
        )
    return DomainStrategyResult(
        title=sanitize_interpretation(result.title, locale=locale),
        title_en=sanitize_interpretation(result.title_en or result.title, locale="en"),
        cards=tuple(safe_cards),
        disclaimers=result.disclaimers,
        role=result.role,
        safety_passed=False,
        prompt=result.prompt,
        locale=result.locale,
        alerts=result.alerts,
    )


def interpret_ziwei_domain_strategy(
    chart_or_ziwei: Mapping[str, Any],
    *,
    locale: str = "zh-TW",
) -> DomainStrategyResult:
    """Translate ``chart_json.ziwei`` alerts into SwiftUI strategy cards.

    Parameters
    ----------
    chart_or_ziwei:
        Either the ``ziwei`` object or a wrapper containing ``ziwei``
        (Jordan fixture shape with ``contrast_with_bazi`` / ``llm_brief``).
    locale:
        ``zh-TW`` (default) or ``en`` for primary copy language.

    Notes
    -----
    This path uses a deterministic composer so CI does not call an external LLM.
    The rendered prompt remains LLM-ready and forbids recomputing star placements.
    """
    ziwei = extract_ziwei_payload(chart_or_ziwei)
    alerts = tuple(_extract_alerts(ziwei))
    prompt = render_domain_strategy_prompt(chart_or_ziwei, locale=locale)
    cards = _compose_cards(alerts, locale=locale)
    title, title_en = _compose_title(cards, locale=locale)
    disclaimers = DISCLAIMERS_EN if locale.lower().startswith("en") else DISCLAIMERS_ZH

    result = DomainStrategyResult(
        title=title,
        title_en=title_en,
        cards=tuple(cards),
        disclaimers=disclaimers,
        role=AGENT_ROLE,
        safety_passed=True,
        prompt=prompt,
        locale=locale,
        alerts=alerts,
    )
    return _sanitize_result_text(result, locale=locale)


def interpret_jordan_fixture(*, locale: str = "zh-TW") -> DomainStrategyResult:
    """Eval helper: run the agent against the Jordan Career/地劫 fixture."""
    return interpret_ziwei_domain_strategy(JORDAN_CAREER_DIJIE_FIXTURE, locale=locale)
