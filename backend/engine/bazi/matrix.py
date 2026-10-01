"""八字 Elemental Matrix Engine (NS-54).

Vertical integration across the Solar-calendar BaZi path:

    TST → 節氣 month bounds (NS-06) → 干支 (NS-08) → 四柱 (NS-09)
      → 五行 / 日主 (NS-10) → typed ``chart_json.bazi`` matrix

Product narrative: Alex’s Day Master is the core system profile; 八字 is
elemental load balancing on the **Solar** Calendar — not lunar palace math.

The product-doc mock contract exposes top-level keys:

- ``day_master``
- ``five_elements``
- ``imbalance``

plus four pillars. The persistence helper embeds those keys into the
NS-03 / NS-09 ``charts.chart_json.bazi`` shape.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Mapping

from engine.bazi.chart import (
    BAZI_CHART_SCHEMA_VERSION,
    BirthInput,
    BaziChart,
    cast_bazi_chart,
    serialize_bazi_chart,
)
from engine.bazi.strength import (
    ALGORITHM_SOURCE as STRENGTH_ALGORITHM,
    ELEMENT_KEYS,
    ELEMENTS_ZH,
    FiveElementScores,
    analyze_element_strength,
)
from engine.calendar.stem_branch import serialize_four_pillars

ALGORITHM_SOURCE = (
    "NS-54 Bazi Elemental Matrix = TST→節氣 month→干支四柱→五行/日主; "
    f"weights via {STRENGTH_ALGORITHM}; "
    "imbalance: ratio≥0.28 Heavy / ≤0.12 Needs"
)

BAZI_MATRIX_SCHEMA = "bazi_matrix"
BAZI_MATRIX_VERSION = 1

# Ideal equal share among 五行; thresholds for load-balancer flags (NS-55).
IDEAL_RATIO = 0.20
HEAVY_RATIO_THRESHOLD = 0.28
NEEDS_RATIO_THRESHOLD = 0.12

ELEMENT_EN_TITLE: dict[str, str] = {
    "木": "Wood",
    "火": "Fire",
    "土": "Earth",
    "金": "Metal",
    "水": "Water",
}


class BaziMatrixError(ValueError):
    """Invalid input or failed elemental matrix computation."""


@dataclass(frozen=True, slots=True)
class ElementFlag:
    """One Heavy / Needs imbalance flag for a 五行 element."""

    element_zh: str
    element_en: str
    element_key: str
    ratio: float
    kind: str  # "heavy" | "needs"

    def to_dict(self) -> dict[str, Any]:
        return {
            "element_zh": self.element_zh,
            "element_en": self.element_en,
            "element_key": self.element_key,
            "ratio": round(self.ratio, 6),
            "kind": self.kind,
            "flag_en": self.flag_en,
            "flag_zh": self.flag_zh,
        }

    @property
    def flag_en(self) -> str:
        """English flag for LLM load-balancer prompts (e.g. ``Heavy Fire``)."""
        if self.kind == "heavy":
            return f"Heavy {self.element_en}"
        return f"Needs {self.element_en}"

    @property
    def flag_zh(self) -> str:
        """Traditional Chinese flag (e.g. ``火偏旺`` / ``需水``)."""
        if self.kind == "heavy":
            return f"{self.element_zh}偏旺"
        return f"需{self.element_zh}"


@dataclass(frozen=True, slots=True)
class ImbalanceAnalysis:
    """Elemental imbalance flags derived from 五行 ratios."""

    heavy: tuple[ElementFlag, ...]
    needs: tuple[ElementFlag, ...]
    thresholds: Mapping[str, float]

    @property
    def is_imbalanced(self) -> bool:
        return bool(self.heavy or self.needs)

    @property
    def flags(self) -> list[str]:
        """English flags — product mock / NS-55 (Heavy Fire, Needs Water)."""
        return [f.flag_en for f in self.heavy] + [f.flag_en for f in self.needs]

    @property
    def flags_zh(self) -> list[str]:
        return [f.flag_zh for f in self.heavy] + [f.flag_zh for f in self.needs]

    def to_dict(self) -> dict[str, Any]:
        return {
            "is_imbalanced": self.is_imbalanced,
            "heavy": [f.to_dict() for f in self.heavy],
            "needs": [f.to_dict() for f in self.needs],
            "flags": self.flags,
            "flags_zh": self.flags_zh,
            "thresholds": {
                "ideal_ratio": self.thresholds["ideal_ratio"],
                "heavy_ratio": self.thresholds["heavy_ratio"],
                "needs_ratio": self.thresholds["needs_ratio"],
            },
            "rules_zh": (
                f"理想比≈{IDEAL_RATIO:.0%}；"
                f"≥{HEAVY_RATIO_THRESHOLD:.0%}偏旺(Heavy)；"
                f"≤{NEEDS_RATIO_THRESHOLD:.0%}偏弱(Needs)"
            ),
        }


@dataclass(frozen=True, slots=True)
class BaziMatrix:
    """Typed elemental matrix for one birth chart.

    Attributes
    ----------
    chart:
        Underlying NS-09 四柱 chart (TST + 節氣 pillars).
    five_elements:
        NS-10 五行 raw + ratio weights.
    imbalance:
        Heavy / Needs flags for the load-balancer agent (NS-55).
    """

    chart: BaziChart
    five_elements: FiveElementScores
    imbalance: ImbalanceAnalysis

    @property
    def day_master_stem(self) -> str:
        return self.chart.day_master


def compute_imbalance(scores: FiveElementScores) -> ImbalanceAnalysis:
    """Derive Heavy / Needs flags from normalized 五行 ratios.

    Thresholds are engine-documented defaults for the MVP load-balancer
    language (NS-55: e.g. ``Heavy Fire``, ``Needs Water``).
    """
    heavy: list[ElementFlag] = []
    needs: list[ElementFlag] = []
    for el in ELEMENTS_ZH:
        ratio = scores.ratios[el]
        key = ELEMENT_KEYS[el]
        en = ELEMENT_EN_TITLE[el]
        if ratio >= HEAVY_RATIO_THRESHOLD:
            heavy.append(
                ElementFlag(
                    element_zh=el,
                    element_en=en,
                    element_key=key,
                    ratio=ratio,
                    kind="heavy",
                )
            )
        elif ratio <= NEEDS_RATIO_THRESHOLD:
            needs.append(
                ElementFlag(
                    element_zh=el,
                    element_en=en,
                    element_key=key,
                    ratio=ratio,
                    kind="needs",
                )
            )
    return ImbalanceAnalysis(
        heavy=tuple(heavy),
        needs=tuple(needs),
        thresholds={
            "ideal_ratio": IDEAL_RATIO,
            "heavy_ratio": HEAVY_RATIO_THRESHOLD,
            "needs_ratio": NEEDS_RATIO_THRESHOLD,
        },
    )


def build_bazi_matrix(birth: BirthInput) -> BaziMatrix:
    """Cast 四柱 via TST/節氣 and evaluate Day Master elemental load.

    Pipeline: NS-07 TST → NS-06/08 month pillars → NS-09 四柱 → NS-10 五行.
    """
    try:
        chart = cast_bazi_chart(birth)
    except Exception as exc:
        raise BaziMatrixError(str(exc)) from exc
    analysis = analyze_element_strength(chart.pillars)
    imbalance = compute_imbalance(analysis.five_elements)
    return BaziMatrix(
        chart=chart,
        five_elements=analysis.five_elements,
        imbalance=imbalance,
    )


def _day_master_payload(chart: BaziChart) -> dict[str, Any]:
    stem = chart.day_master
    element_zh = chart.pillars.day.ganzhi.stem_element
    return {
        "stem": stem,
        "element_zh": element_zh,
        "element_en": ELEMENT_EN_TITLE[element_zh].lower(),
        "element_key": ELEMENT_KEYS[element_zh],
        "label_zh": f"{stem}{element_zh}",
    }


def _five_elements_payload(scores: FiveElementScores) -> dict[str, Any]:
    """Product-doc ``five_elements`` mock — ratios + raw weights."""
    base = scores.to_dict()
    return {
        "wood": base["ratios"]["wood"],
        "fire": base["ratios"]["fire"],
        "earth": base["ratios"]["earth"],
        "metal": base["ratios"]["metal"],
        "water": base["ratios"]["water"],
        "ratios": base["ratios"],
        "ratios_zh": base["ratios_zh"],
        "raw": base["raw"],
        "total_raw": base["total_raw"],
        "by_element": base["by_element"],
    }


def serialize_bazi_matrix(matrix: BaziMatrix) -> dict[str, Any]:
    """Emit the product-doc typed JSON mock.

    Required top-level keys: ``day_master``, ``five_elements``, ``imbalance``,
    plus four ``pillars`` and elemental weights.
    """
    pillars_payload = serialize_four_pillars(matrix.chart.pillars)
    return {
        "version": BAZI_MATRIX_VERSION,
        "schema": BAZI_MATRIX_SCHEMA,
        "algorithm": ALGORITHM_SOURCE,
        "day_master": _day_master_payload(matrix.chart),
        "pillars": pillars_payload["pillars"],
        "labels": matrix.chart.labels,
        "five_elements": _five_elements_payload(matrix.five_elements),
        "imbalance": matrix.imbalance.to_dict(),
        "true_solar": {
            "datetime": matrix.chart.true_solar.true_solar_datetime.isoformat(),
            "total_offset_minutes": matrix.chart.true_solar.total_offset_minutes,
        },
    }


def to_chart_json_bazi(birth: BirthInput) -> dict[str, Any]:
    """Build ``charts.chart_json.bazi`` (NS-03) with matrix mock keys.

    Merges the NS-09 serialized chart with top-level ``five_elements`` and
    ``imbalance`` so persistence matches both the rich chart schema and the
    product-doc mock (``day_master``, ``five_elements``, ``imbalance``).
    """
    matrix = build_bazi_matrix(birth)
    payload = dict(serialize_bazi_chart(matrix.chart))
    payload["five_elements"] = _five_elements_payload(matrix.five_elements)
    payload["imbalance"] = matrix.imbalance.to_dict()
    payload["matrix"] = {
        "version": BAZI_MATRIX_VERSION,
        "schema": BAZI_MATRIX_SCHEMA,
        "algorithm": ALGORITHM_SOURCE,
    }
    # Ensure day_master remains the NS-09 object (already present) and
    # product mock can also read stem/element from it.
    assert payload.get("version") == BAZI_CHART_SCHEMA_VERSION
    return payload
