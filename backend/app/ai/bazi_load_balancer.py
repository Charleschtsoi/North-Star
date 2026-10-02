"""Bazi LLM Interpretation Agent — elemental load balancer (NS-55).

Translates deterministic ``chart_json.bazi`` imbalance flags (e.g. Heavy Fire,
Needs Water) into modern career + routine action levers for SwiftUI.

Trust boundary (Product Spec / Alex load-balancing brief):
- Engine owns truth (干支 / 五行 math).
- This agent owns translation only — it **never** recomputes pillars.
- Shares the NS-40 safety moderation layer (no death / illness / fear language).

Role key: ``elemental_load_balancer`` (sibling of ZWDS domain strategist NS-58).
"""

from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any, Literal, Mapping, Sequence

from app.ai.safety import is_unsafe, moderate_output, sanitize_interpretation

AGENT_ROLE = "elemental_load_balancer"

LeverKind = Literal["career", "routine"]

# ---------------------------------------------------------------------------
# System prompt — LLM-ready; also asserted in unit tests
# ---------------------------------------------------------------------------

SYSTEM_PROMPT = """\
You are NorthStar (北辰), agent role: elemental_load_balancer.

Input is a deterministic chart_json.bazi payload from the engine.
You TRANSLATE imbalances into real-world actions. You do NOT recalculate.

HARD RULES:
- NEVER recalculate 干支 (Heavenly Stems / Earthly Branches) or 五行 math.
- NEVER invent a different Day Master (日主) or rewrite pillar labels.
- Trust imbalance flags exactly as given (e.g. Heavy Fire, Needs Water).
- Tone: modern, slightly philosophical — not fortune-teller clichés.
- Safety: NEVER predict death, serious illness, or use fear-based language.
- Primary language: Traditional Chinese (zh-TW); English secondary.

Output JSON schema for SwiftUI:
{
  "title": string,
  "levers": [
    {"kind": "career"|"routine", "label": string, "action": string, "element_focus": string}
  ],
  "disclaimers": [string, ...]
}
Provide at least 2 career levers and 2 routine levers when imbalances exist.
"""

DISCLAIMERS_ZH: tuple[str, ...] = (
    "此建議依引擎輸出的五行偏重翻譯而成，並非重新排盤。",
    "地圖不是判決——把槓桿當節奏提示，而非命運保證。",
)

DISCLAIMERS_EN: tuple[str, ...] = (
    "These levers translate engine imbalance flags; pillars were not recomputed.",
    "Treat this as a tempo map, not a verdict or guarantee.",
)

# Career / routine libraries keyed by English element name (Fire, Water, …).
_CAREER_FOR_NEED: dict[str, tuple[str, str]] = {
    "Water": (
        "選擇能「流動與調度」的領域——物流、航運、供應鏈、水文／資料管線。",
        "Prefer domains that move and circulate — logistics, shipping, supply-chain, data pipelines.",
    ),
    "Metal": (
        "偏向結構與標準的工作——審核、法遵、工程規範、品質系統。",
        "Lean into structure and standards — audit, compliance, engineering specs, quality systems.",
    ),
    "Wood": (
        "給成長留空間——產品成長、教學、內容編輯、長期專案孵化。",
        "Leave room to grow — product growth, teaching, editorial work, long-horizon incubation.",
    ),
    "Fire": (
        "需要可見度時再上台——品牌、演講、對外溝通，但別讓熱度變成唯一燃料。",
        "Use visibility when needed — brand, speaking, external comms — without making heat the only fuel.",
    ),
    "Earth": (
        "鞏固中樞角色——營運整合、客戶成功、專案協調、土地／實體資產管理。",
        "Anchor hub roles — ops integration, customer success, project coordination, physical assets.",
    ),
}

_ROUTINE_FOR_NEED: dict[str, tuple[str, str]] = {
    "Water": (
        "在水邊或清晨安排深度工作；傍晚散步或短暫冷水沖淋，幫系統降溫。",
        "Schedule deep work near water or early morning; an evening walk or brief cold rinse cools the cluster.",
    ),
    "Metal": (
        "用固定收工儀式與清單收斂當日輸出，少開即興戰場。",
        "Close the day with a fixed shutdown ritual and a short list — fewer improvised battlefields.",
    ),
    "Wood": (
        "每天留一小段伸展或戶外步行，讓身體先長一點再談產出。",
        "Keep a short stretch or outdoor walk daily — grow the body a little before forcing output.",
    ),
    "Fire": (
        "保留一段高專注「點火」時段，但設鬧鐘收工，避免長燃過載。",
        "Keep one focused ignition block — then alarm-off, so the burn does not run all night.",
    ),
    "Earth": (
        "定時用餐與睡眠錨點；把桌面與行程整理成可依賴的地基。",
        "Anchor meals and sleep; tidy desk and calendar into a ground you can trust.",
    ),
}

_CAREER_FOR_HEAVY: dict[str, tuple[str, str]] = {
    "Fire": (
        "少接「舞台燈」型專案；把曝光換成可循環的後勤與流程優化。",
        "Take fewer stage-light projects; trade exposure for circulating ops and process work.",
    ),
    "Water": (
        "別再堆疊更多會議與資訊流；選一個渠道深做，其餘靜音。",
        "Stop stacking more meetings and info streams — deepen one channel, mute the rest.",
    ),
    "Wood": (
        "暫緩再開新線；先把既有枝幹修剪到可維護的規模。",
        "Pause new branches; prune existing lines to a maintainable size.",
    ),
    "Metal": (
        "放寬過度剛性的規則；留一點彈性給協作與例外處理。",
        "Loosen over-rigid rules; leave slack for collaboration and exceptions.",
    ),
    "Earth": (
        "減少同時扛太多協調中心；把責任邊界畫清楚再接案。",
        "Stop being every hub at once — draw responsibility edges before taking more.",
    ),
}

_ROUTINE_FOR_HEAVY: dict[str, tuple[str, str]] = {
    "Fire": (
        "削減深夜刷訊息與過量咖啡——少加一把火，比再聽一集激勵來得有效。",
        "Cut late-night doomscrolling and excess caffeine — one less spark beats another hype podcast.",
    ),
    "Water": (
        "資訊節食：固定收訊窗口，其餘時間離線，避免情緒潮汐反覆。",
        "Info fast: fixed inbox windows, offline otherwise — fewer emotional tides.",
    ),
    "Wood": (
        "停止同時養太多習慣實驗；選一個生長點堅持兩週。",
        "Stop running too many habit experiments — pick one growth point for two weeks.",
    ),
    "Metal": (
        "每週留一塊無清單空白時間，練習「不做」也算完成。",
        "Keep a blank no-list block weekly — practice finishing by not doing.",
    ),
    "Earth": (
        "減少囤積與過度備料；清掉不用的承諾與物件。",
        "Reduce stockpiling and over-prepping — clear unused commitments and clutter.",
    ),
}

_ELEMENT_ZH: dict[str, str] = {
    "Wood": "木",
    "Fire": "火",
    "Earth": "土",
    "Metal": "金",
    "Water": "水",
}


@dataclass(frozen=True, slots=True)
class LoadBalancerLever:
    """One career or routine action lever for SwiftUI cards."""

    kind: LeverKind
    label: str
    action: str
    element_focus: str
    label_en: str = ""
    action_en: str = ""

    def to_dict(self) -> dict[str, Any]:
        return {
            "kind": self.kind,
            "label": self.label,
            "action": self.action,
            "element_focus": self.element_focus,
            "label_en": self.label_en,
            "action_en": self.action_en,
        }


@dataclass(frozen=True, slots=True)
class LoadBalancerResult:
    """SwiftUI-ready elemental load-balancer payload."""

    title: str
    levers: tuple[LoadBalancerLever, ...]
    disclaimers: tuple[str, ...]
    role: str = AGENT_ROLE
    safety_passed: bool = True
    prompt: str = ""
    title_en: str = ""
    day_master: str = ""
    flags: tuple[str, ...] = field(default_factory=tuple)
    locale: str = "zh-TW"

    def to_dict(self) -> dict[str, Any]:
        return {
            "title": self.title,
            "title_en": self.title_en,
            "levers": [lever.to_dict() for lever in self.levers],
            "disclaimers": list(self.disclaimers),
            "role": self.role,
            "safety_passed": self.safety_passed,
            "day_master": self.day_master,
            "flags": list(self.flags),
            "locale": self.locale,
            "prompt": self.prompt,
        }

    def as_swiftui_payload(self) -> dict[str, Any]:
        """Minimal keys for SwiftUI decoding: title, levers[], disclaimers."""
        return {
            "title": self.title,
            "levers": [
                {
                    "kind": lever.kind,
                    "label": lever.label,
                    "action": lever.action,
                    "element_focus": lever.element_focus,
                }
                for lever in self.levers
            ],
            "disclaimers": list(self.disclaimers),
        }


# ---------------------------------------------------------------------------
# Alex Fire / Water eval fixture (product narrative mock — NS-55 AC)
# ---------------------------------------------------------------------------

ALEX_FIRE_WATER_FIXTURE: dict[str, Any] = {
    "calendar": "solar_jieqi",
    "day_master": {"stem": "丙", "element": "fire", "label": "丙火"},
    "pillars": {
        "year": {"stem": "壬", "branch": "申", "element_hint": "water/metal"},
        "month": {"stem": "丁", "branch": "未", "element_hint": "fire/earth"},
        "day": {"stem": "丙", "branch": "午", "element_hint": "fire"},
        "hour": {"stem": "甲", "branch": "午", "element_hint": "wood/fire"},
    },
    "five_elements": {
        "wood": 0.18,
        "fire": 0.46,
        "earth": 0.16,
        "metal": 0.12,
        "water": 0.08,
    },
    "imbalance": {
        "is_imbalanced": True,
        "heavy": [
            {
                "element_zh": "火",
                "element_en": "Fire",
                "element_key": "fire",
                "ratio": 0.46,
                "kind": "heavy",
                "flag_en": "Heavy Fire",
                "flag_zh": "火偏旺",
            }
        ],
        "needs": [
            {
                "element_zh": "水",
                "element_en": "Water",
                "element_key": "water",
                "ratio": 0.08,
                "kind": "needs",
                "flag_en": "Needs Water",
                "flag_zh": "需水",
            }
        ],
        "flags": ["Heavy Fire", "Needs Water"],
        "flags_zh": ["火偏旺", "需水"],
        "over_accumulated": ["fire"],
        "critical_lack": ["water"],
        "favorable_elements": ["water", "metal"],
        "reduce_elements": ["fire", "wood"],
    },
    "day_master_strength": {
        "score": 0.78,
        "label": "overloaded",
        "metaphor": "service_under_heavy_load",
    },
}


def build_system_prompt() -> str:
    """Return the load-balancer system prompt (forbids 干支 / 五行 recalculation)."""
    return SYSTEM_PROMPT


def extract_bazi_payload(chart_or_bazi: Mapping[str, Any]) -> dict[str, Any]:
    """Accept either full ``chart_json`` or the ``bazi`` subtree."""
    if not chart_or_bazi:
        raise ValueError("bazi_json_required")
    if "bazi" in chart_or_bazi and isinstance(chart_or_bazi["bazi"], Mapping):
        return dict(chart_or_bazi["bazi"])
    return dict(chart_or_bazi)


def _day_master_label(bazi: Mapping[str, Any]) -> str:
    dm = bazi.get("day_master")
    if isinstance(dm, Mapping):
        label = str(dm.get("label") or "").strip()
        if label:
            return label
        stem = str(dm.get("stem") or "").strip()
        element = str(dm.get("element") or "").strip()
        if stem and element:
            el_zh = {
                "wood": "木",
                "fire": "火",
                "earth": "土",
                "metal": "金",
                "water": "水",
            }.get(element.lower(), element)
            return f"{stem}{el_zh}"
        return stem
    if isinstance(dm, str) and dm.strip():
        return dm.strip()
    # NS-09 chart shape: day stem at pillars.day.stem
    pillars = bazi.get("pillars")
    if isinstance(pillars, Mapping):
        day = pillars.get("day")
        if isinstance(day, Mapping) and day.get("stem"):
            return str(day["stem"])
    return ""


def _imbalance_flags(bazi: Mapping[str, Any]) -> list[str]:
    imb = bazi.get("imbalance")
    if not isinstance(imb, Mapping):
        return []
    flags = imb.get("flags")
    if isinstance(flags, Sequence) and not isinstance(flags, (str, bytes)):
        return [str(f) for f in flags if str(f).strip()]
    # Product-doc alternate keys
    out: list[str] = []
    for key, prefix in (("over_accumulated", "Heavy"), ("critical_lack", "Needs")):
        vals = imb.get(key)
        if isinstance(vals, Sequence) and not isinstance(vals, (str, bytes)):
            for v in vals:
                name = str(v).strip().title()
                # fire → Fire
                if name.lower() in {"wood", "fire", "earth", "metal", "water"}:
                    name = name.title()
                out.append(f"{prefix} {name}")
    return out


def _parse_flag(flag: str) -> tuple[str, str] | None:
    """Return (kind, ElementEn) for ``Heavy Fire`` / ``Needs Water``."""
    text = flag.strip()
    for prefix, kind in (("Heavy ", "heavy"), ("Needs ", "needs")):
        if text.startswith(prefix):
            element = text[len(prefix) :].strip().title()
            if element in _ELEMENT_ZH:
                return kind, element
    return None


def build_user_prompt(bazi: Mapping[str, Any], *, locale: str = "zh-TW") -> str:
    """Build the user message that injects engine JSON without inviting recompute."""
    day_master = _day_master_label(bazi)
    flags = _imbalance_flags(bazi)
    five = bazi.get("five_elements") or {}
    return (
        f"locale={locale}\n"
        f"role={AGENT_ROLE}\n"
        f"day_master={day_master}\n"
        f"imbalance_flags={flags}\n"
        f"five_elements={five}\n"
        "INSTRUCTION: Translate the flags into career + routine levers. "
        "Do not recalculate 干支 or 五行. Do not change the Day Master.\n"
        f"bazi_json={dict(bazi)}\n"
    )


def render_load_balancer_prompt(bazi: Mapping[str, Any], *, locale: str = "zh-TW") -> str:
    """Full prompt = system + user (LLM-ready)."""
    return f"{build_system_prompt()}\n---\n{build_user_prompt(bazi, locale=locale)}"


def _compose_levers(flags: Sequence[str], *, locale: str) -> list[LoadBalancerLever]:
    """Deterministic composer: map Heavy/Needs flags → career + routine levers."""
    levers: list[LoadBalancerLever] = []
    zh_primary = not locale.lower().startswith("en")

    for flag in flags:
        parsed = _parse_flag(flag)
        if not parsed:
            continue
        kind, element = parsed
        el_zh = _ELEMENT_ZH[element]

        if kind == "needs":
            career_zh, career_en = _CAREER_FOR_NEED[element]
            routine_zh, routine_en = _ROUTINE_FOR_NEED[element]
            career_label_zh = f"補{el_zh}・事業槓桿"
            career_label_en = f"Need {element} · career lever"
            routine_label_zh = f"補{el_zh}・日常槓桿"
            routine_label_en = f"Need {element} · routine lever"
        else:
            career_zh, career_en = _CAREER_FOR_HEAVY[element]
            routine_zh, routine_en = _ROUTINE_FOR_HEAVY[element]
            career_label_zh = f"降{el_zh}・事業槓桿"
            career_label_en = f"Heavy {element} · career lever"
            routine_label_zh = f"降{el_zh}・日常槓桿"
            routine_label_en = f"Heavy {element} · routine lever"

        levers.append(
            LoadBalancerLever(
                kind="career",
                label=career_label_en if not zh_primary else career_label_zh,
                action=career_en if not zh_primary else career_zh,
                element_focus=element,
                label_en=career_label_en,
                action_en=career_en,
            )
        )
        levers.append(
            LoadBalancerLever(
                kind="routine",
                label=routine_label_en if not zh_primary else routine_label_zh,
                action=routine_en if not zh_primary else routine_zh,
                element_focus=element,
                label_en=routine_label_en,
                action_en=routine_en,
            )
        )

    return levers


def _compose_title(day_master: str, flags: Sequence[str], *, locale: str) -> tuple[str, str]:
    flag_text = "、".join(flags) if flags else "五行相對平衡"
    flag_text_en = ", ".join(flags) if flags else "relatively balanced elements"
    dm = day_master or "日主"
    title_zh = f"{dm}・元素負載平衡：{flag_text}"
    title_en = f"{dm} · elemental load balance: {flag_text_en}"
    if locale.lower().startswith("en"):
        return title_en, title_en
    return title_zh, title_en


def _sanitize_result_text(result: LoadBalancerResult, *, locale: str) -> LoadBalancerResult:
    """Run NS-40 safety moderation across title + lever copy."""
    chunks = [result.title, *result.disclaimers]
    for lever in result.levers:
        chunks.extend([lever.label, lever.action, lever.label_en, lever.action_en])
    blob = " ".join(c for c in chunks if c)
    moderation = moderate_output(blob, locale=locale)
    if moderation.accepted and not is_unsafe(blob):
        return result

    # Rebuild with sanitized fragments; keep structure for SwiftUI.
    safe_title = sanitize_interpretation(result.title, locale=locale)
    safe_levers: list[LoadBalancerLever] = []
    for lever in result.levers:
        safe_levers.append(
            LoadBalancerLever(
                kind=lever.kind,
                label=sanitize_interpretation(lever.label, locale=locale),
                action=sanitize_interpretation(lever.action, locale=locale),
                element_focus=lever.element_focus,
                label_en=sanitize_interpretation(lever.label_en or lever.label, locale="en"),
                action_en=sanitize_interpretation(lever.action_en or lever.action, locale="en"),
            )
        )
    return LoadBalancerResult(
        title=safe_title,
        title_en=sanitize_interpretation(result.title_en or result.title, locale="en"),
        levers=tuple(safe_levers),
        disclaimers=result.disclaimers,
        role=result.role,
        safety_passed=False,
        prompt=result.prompt,
        day_master=result.day_master,
        flags=result.flags,
        locale=result.locale,
    )


def interpret_bazi_load_balance(
    chart_or_bazi: Mapping[str, Any],
    *,
    locale: str = "zh-TW",
) -> LoadBalancerResult:
    """Translate ``chart_json.bazi`` imbalances into SwiftUI action levers.

    Parameters
    ----------
    chart_or_bazi:
        Either the ``bazi`` object or a wrapper containing ``bazi``.
    locale:
        ``zh-TW`` (default) or ``en`` for primary copy language.

    Notes
    -----
    This path uses a deterministic composer so CI does not call an external LLM.
    The rendered prompt remains LLM-ready and forbids 干支 / 五行 recalculation.
    """
    bazi = extract_bazi_payload(chart_or_bazi)
    day_master = _day_master_label(bazi)
    flags = tuple(_imbalance_flags(bazi))
    prompt = render_load_balancer_prompt(bazi, locale=locale)
    levers = _compose_levers(flags, locale=locale)
    title, title_en = _compose_title(day_master, flags, locale=locale)
    disclaimers = DISCLAIMERS_EN if locale.lower().startswith("en") else DISCLAIMERS_ZH

    # Ensure Alex-class Heavy Fire / Needs Water always yields ≥2 career + ≥2 routine
    # when both flags present; composer already emits 2 per flag.
    result = LoadBalancerResult(
        title=title,
        title_en=title_en,
        levers=tuple(levers),
        disclaimers=disclaimers,
        role=AGENT_ROLE,
        safety_passed=True,
        prompt=prompt,
        day_master=day_master,
        flags=flags,
        locale=locale,
    )
    return _sanitize_result_text(result, locale=locale)


def interpret_alex_fixture(*, locale: str = "zh-TW") -> LoadBalancerResult:
    """Eval helper: run the agent against the Alex Fire/Water fixture."""
    return interpret_bazi_load_balance(ALEX_FIRE_WATER_FIXTURE, locale=locale)
