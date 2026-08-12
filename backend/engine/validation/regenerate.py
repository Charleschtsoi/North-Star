"""Regenerate frozen 紫微 full-chart goldens from birth fixtures (NS-21).

Run from ``backend/``::

    python -m engine.validation.regenerate

Domain experts review the JSON diff before committing. See
``docs/engine/golden-cases.md``.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

from engine.validation.snapshot import extract_ziwei_snapshot, normalize_birth_dict

_DATA = Path(__file__).resolve().parents[1] / "data"
_BAZI_REF = _DATA / "bazi_reference_charts.json"
_OUT = _DATA / "ziwei_full_chart_snapshots.json"

# Extra births beyond the 22 八字 references so the suite stays ≥24.
_EXTRA_BIRTHS: list[dict[str, Any]] = [
    {
        "id": "beijing_spring_1990",
        "gender": "female",
        "calendar": "solar",
        "civil": {
            "year": 1990,
            "month": 3,
            "day": 21,
            "hour": 6,
            "minute": 15,
        },
        "location": {
            "latitude": 39.9042,
            "longitude": 116.4074,
            "timezone": "Asia/Shanghai",
        },
    },
    {
        "id": "kaohsiung_winter_1985",
        "gender": "male",
        "calendar": "solar",
        "civil": {
            "year": 1985,
            "month": 12,
            "day": 8,
            "hour": 22,
            "minute": 40,
        },
        "location": {
            "latitude": 22.6273,
            "longitude": 120.3014,
            "timezone": "Asia/Taipei",
        },
    },
    {
        "id": "macau_autumn_2001",
        "gender": "female",
        "calendar": "solar",
        "civil": {
            "year": 2001,
            "month": 9,
            "day": 15,
            "hour": 11,
            "minute": 0,
        },
        "location": {
            "latitude": 22.1987,
            "longitude": 113.5439,
            "timezone": "Asia/Macau",
        },
    },
]


def _birth_payload(row: dict[str, Any]) -> dict[str, Any]:
    return {
        "gender": row["gender"],
        "calendar": row.get("calendar", "solar"),
        "civil": row["civil"],
        "location": row["location"],
        **(
            {"lunar_label": row["lunar_label"]}
            if "lunar_label" in row
            else {}
        ),
        **({"is_leap": row["is_leap"]} if "is_leap" in row else {}),
    }


def build_document() -> dict[str, Any]:
    """Build the versioned snapshots document."""
    bazi_rows = json.loads(_BAZI_REF.read_text(encoding="utf-8"))
    cases: list[dict[str, Any]] = []
    for row in bazi_rows:
        birth = _birth_payload(row)
        expected = extract_ziwei_snapshot(normalize_birth_dict(row))
        cases.append(
            {
                "id": row["id"],
                "source": "bazi_reference_charts.json",
                "birth": birth,
                "expected": expected,
            }
        )
    for row in _EXTRA_BIRTHS:
        birth = _birth_payload(row)
        expected = extract_ziwei_snapshot(normalize_birth_dict(row))
        cases.append(
            {
                "id": row["id"],
                "source": "ns21_extra",
                "birth": birth,
                "expected": expected,
            }
        )
    return {
        "version": 1,
        "schema": "ziwei_full_chart_snapshots",
        "algorithm": (
            "Full 紫微命盤 freeze via cast_ziwei_chart + brightness lookup "
            "(NS-13…NS-18 composition; NS-21 validation suite)"
        ),
        "notes": [
            "Each case stores every star's palace (十四主星 + MVP 輔煞).",
            "Regenerate with: python -m engine.validation.regenerate",
            "Domain expert review required before accepting algorithm changes.",
        ],
        "cases": cases,
    }


def main() -> None:
    doc = build_document()
    _OUT.write_text(
        json.dumps(doc, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"Wrote {len(doc['cases'])} snapshots → {_OUT}")


if __name__ == "__main__":
    main()
