"""NS-40 — AI dual-system daily insight prompts + safety.

Acceptance criteria:
  AC1: Jinja2 prompt templates inject dual-chart transit context
  AC2: System prompt enforces tone + safety rules
  AC3: Moderation rejects harmful outputs
  AC4: Sample library of approved push/daily lines for QA
  AC5: zh-TW primary; en secondary generation path stubbed
"""

from __future__ import annotations

from pathlib import Path

import pytest

from app.ai.composer import compose_daily_insight
from app.ai.daily_insight import (
    EN_GENERATION_STUBBED,
    EN_STUB_NOTE,
    extract_dual_transit_context,
    generate_daily_insight,
)
from app.ai.prompts import prompt_injects_context, render_daily_prompt
from app.ai.sample_library import (
    approved_daily_lines,
    approved_push_lines,
    load_approved_lines,
    reset_sample_library_cache,
    sample_library_path,
)
from app.ai.safety import is_unsafe, moderate_output
from app.services.daily_batch import ground_daily_reading_text

TEMPLATES = Path(__file__).resolve().parents[1] / "app" / "ai" / "templates"


@pytest.fixture(autouse=True)
def _reset_samples():
    reset_sample_library_cache()
    yield
    reset_sample_library_cache()


def _sample_transit() -> dict:
    return {
        "version": 1,
        "schema": "daily_transit",
        "transit_date": "2026-09-09",
        "day_ganzhi": {"label": "丙午", "gz": "丙午"},
        "day_master": "壬水",
        "bazi_transit": {"ten_god": "偏財", "ten_god_group": "財才"},
        "ziwei_transit": {
            "liuri_palace": "遷移",
            "liuri_palace_branch_index": 6,
            "liuri_palace_stars": [
                {"name_zh": "太陽"},
                {"name_zh": "巨門"},
            ],
        },
        "categories": [
            {"id": "career", "name_zh": "事業", "score": 72},
            {"id": "finance", "name_zh": "財運", "score": 68},
            {"id": "love", "name_zh": "感情", "score": 55},
            {"id": "health", "name_zh": "健康", "score": 70},
        ],
        "yi": ["整理思緒", "深度工作"],
        "ji": ["硬談感情", "遠行衝動"],
        "one_liner": "今日壬水遇流日丙午，偏財入遷移。順著這股氣走，不必用力。",
    }


class TestDualChartPromptInjection:
    """AC1: Jinja2 prompt templates inject dual-chart transit context."""

    def test_daily_template_includes_system_tone(self):
        tone = (TEMPLATES / "system_tone.j2").read_text(encoding="utf-8")
        daily = (TEMPLATES / "daily_insight.j2").read_text(encoding="utf-8")
        assert "system_tone.j2" in daily
        assert "NEVER predict death" in tone
        assert "fortune-teller" in tone.lower() or "cliché" in tone.lower() or "cliches" in tone.lower()

    def test_render_daily_prompt_injects_dual_transit_fields(self):
        ctx = extract_dual_transit_context(_sample_transit())
        prompt = render_daily_prompt(
            locale="zh-TW",
            rag_context="(fixture fragment)",
            **ctx.as_prompt_kwargs(),
        )
        assert prompt_injects_context(
            prompt,
            one_liner=ctx.one_liner,
            day_master="壬水",
            day_ganzhi="丙午",
            ten_god="偏財",
            liuri_palace="遷移",
            focus_stars="太陽",
        )
        assert "Dual-chart transit context" in prompt
        assert "事業:72" in prompt or "事業" in prompt
        assert "整理思緒" in prompt
        assert "硬談感情" in prompt
        assert "Traditional Chinese" in prompt or "繁體" in prompt

    def test_extract_supports_legacy_ns39_shape(self):
        ctx = extract_dual_transit_context(
            {
                "ziwei": {"focus_star": "太陽", "focus_palace": "遷移"},
                "bazi": {"shishen": "正官"},
                "one_liner": "今日流日提醒你放慢一點。",
            }
        )
        assert ctx.focus_stars == "太陽"
        assert ctx.liuri_palace == "遷移"
        assert ctx.ten_god == "正官"


class TestSystemToneAndSafety:
    """AC2: System prompt enforces tone + safety rules."""

    def test_rendered_prompt_embeds_tone_and_safety(self):
        prompt = render_daily_prompt(
            one_liner="今日提醒。",
            day_master="壬水",
            day_ganzhi="丙午",
            ten_god="偏財",
            liuri_palace="遷移",
            focus_stars="太陽",
            locale="zh-TW",
        )
        lowered = prompt.lower()
        assert "northstar" in lowered or "北辰" in prompt
        assert "philosophical" in lowered or "fortune-teller" in lowered
        assert "never predict death" in lowered
        assert "fear-based" in lowered
        assert "zh-tw" in lowered or "繁體" in prompt


class TestModerationRejectsHarmful:
    """AC3: Moderation rejects harmful outputs."""

    def test_moderate_rejects_death_illness_fear(self):
        bad = "今年必有死亡之兆，你會得重病，血光之災。"
        result = moderate_output(bad, locale="zh-TW")
        assert result.accepted is False
        assert result.reason == "harmful_content"
        assert not is_unsafe(result.text)
        assert "死亡" not in result.text
        assert "重病" not in result.text

    def test_moderate_accepts_agency_copy(self):
        good = "壬水遇偏財入遷移。地圖不是判決——選一個焦點就好。"
        result = moderate_output(good, locale="zh-TW")
        assert result.accepted is True
        assert result.text == good

    def test_generate_pipeline_rejects_unsafe_composer_override(self, monkeypatch):
        from app.ai import daily_insight as mod

        def _unsafe_compose(**kwargs):
            from app.ai.composer import ComposedCard

            return ComposedCard(
                text_zh="小心死亡與癌症，必分手。",
                text_en="you will die of cancer",
            )

        monkeypatch.setattr(mod, "compose_daily_insight", _unsafe_compose)
        result = generate_daily_insight(
            one_liner="seed",
            transit_data=_sample_transit(),
            locale="zh-TW",
            include_rag=False,
        )
        assert result.moderation.accepted is False
        assert not is_unsafe(result.text_zh)
        assert "死亡" not in result.text_zh


class TestSampleLibrary:
    """AC4: Sample library of approved push/daily lines for QA."""

    def test_library_file_exists_and_loads(self):
        path = sample_library_path()
        assert path.is_file()
        lines = load_approved_lines()
        assert len(lines) >= 5
        assert all(line.approved for line in lines)

    def test_has_dual_system_daily_and_push_lines(self):
        daily = approved_daily_lines(locale="zh-TW")
        push = approved_push_lines(locale="zh-TW")
        assert daily
        assert push
        assert any("bazi" in line.systems and "ziwei" in line.systems for line in daily)
        # Spec §4.2 examples present
        texts = {line.text for line in load_approved_lines()}
        assert any("壬水遇貪狼化忌" in t for t in texts)
        assert any("丙火沖你的壬水" in t for t in texts)

    def test_all_approved_lines_pass_safety(self):
        for line in load_approved_lines():
            assert not is_unsafe(line.text), line.id


class TestLocalePrimaryAndEnStub:
    """AC5: zh-TW primary; en secondary generation path stubbed."""

    def test_zh_tw_is_primary_output(self):
        result = generate_daily_insight(
            one_liner="今日壬水遇流日丙午，偏財入遷移。",
            transit_data=_sample_transit(),
            locale="zh-TW",
        )
        assert result.text == result.text_zh
        assert any("\u4e00" <= ch <= "\u9fff" for ch in result.text_zh)
        assert "壬水" in result.text_zh or "遷移" in result.text_zh or "偏財" in result.text_zh

    def test_english_path_is_stubbed(self):
        assert EN_GENERATION_STUBBED is True
        assert "stubbed" in EN_STUB_NOTE.lower()
        result = generate_daily_insight(
            one_liner="Today’s seed.",
            transit_data=_sample_transit(),
            locale="en",
        )
        assert result.en_stubbed is True
        assert result.text == result.text_en
        assert "BaZi" in result.text_en or "verdict" in result.text_en.lower()

    def test_compose_daily_merges_both_systems(self):
        card = compose_daily_insight(
            one_liner="seed",
            day_master="壬水",
            day_ganzhi="丙午",
            ten_god="偏財",
            liuri_palace="遷移",
            focus_stars="太陽",
        )
        assert "壬水" in card.text_zh
        assert "遷移" in card.text_zh
        assert "判決" in card.text_zh or "焦點" in card.text_zh


class TestDailyBatchWireUp:
    def test_ground_daily_reading_uses_ns40_polish(self):
        transit = _sample_transit()
        text, prompt = ground_daily_reading_text(transit["one_liner"], transit)
        assert text
        assert not is_unsafe(text)
        assert "Dual-chart transit context" in prompt
        assert "壬水" in prompt
        assert "遷移" in prompt
        assert "NEVER predict death" in prompt or "fear-based" in prompt.lower()
