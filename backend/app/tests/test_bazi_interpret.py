"""NS-55 — Bazi LLM Interpretation Agent (elemental load balancer).

Acceptance criteria:
  AC1: System prompt forbids recalculating 干支 / 五行 math
  AC2: Translates imbalances (e.g. Heavy Fire, Needs Water) into modern
       career + routine actions
  AC3: Output structured for SwiftUI (title, levers[], disclaimers)
  AC4: Safety filter: no death/illness/fear language
  AC5: Eval set includes Alex Fire/Water fixture
"""

from __future__ import annotations

import pytest

from app.ai.bazi_load_balancer import (
    ALEX_FIRE_WATER_FIXTURE,
    AGENT_ROLE,
    SYSTEM_PROMPT,
    build_system_prompt,
    build_user_prompt,
    extract_bazi_payload,
    interpret_alex_fixture,
    interpret_bazi_load_balance,
    render_load_balancer_prompt,
)
from app.ai.safety import is_unsafe


class TestSystemPromptForbidsRecalculation:
    """AC1: System prompt forbids recalculating 干支 / 五行 math."""

    def test_system_prompt_constant_forbids_recompute(self):
        prompt = build_system_prompt()
        assert prompt == SYSTEM_PROMPT
        assert AGENT_ROLE in prompt
        assert "elemental_load_balancer" in prompt
        lowered = prompt.lower()
        assert "never recalculate" in lowered or "do not recalculate" in lowered
        assert "干支" in prompt
        assert "五行" in prompt
        assert "day master" in lowered or "日主" in prompt

    def test_full_prompt_embeds_forbid_rules_and_engine_json(self):
        prompt = render_load_balancer_prompt(ALEX_FIRE_WATER_FIXTURE)
        assert "NEVER recalculate" in prompt or "Do not recalculate" in prompt
        assert "干支" in prompt
        assert "五行" in prompt
        assert "Heavy Fire" in prompt
        assert "Needs Water" in prompt
        assert "丙火" in prompt
        # Must not instruct the model to cast pillars
        assert "recompute_pillars" not in prompt.lower() or "do_not" in prompt.lower()

    def test_user_prompt_instructs_translate_only(self):
        user = build_user_prompt(ALEX_FIRE_WATER_FIXTURE)
        assert "Do not recalculate 干支 or 五行" in user
        assert "Do not change the Day Master" in user
        assert "imbalance_flags=" in user


class TestTranslateImbalancesToActions:
    """AC2: Translate Heavy Fire / Needs Water into career + routine actions."""

    def test_alex_maps_fire_water_to_career_and_routine(self):
        result = interpret_alex_fixture(locale="zh-TW")
        assert "Heavy Fire" in result.flags
        assert "Needs Water" in result.flags

        career = [lever for lever in result.levers if lever.kind == "career"]
        routine = [lever for lever in result.levers if lever.kind == "routine"]
        assert len(career) >= 2
        assert len(routine) >= 2

        # Needs Water → logistics / shipping / circulation language
        water_career = next(lever for lever in career if lever.element_focus == "Water")
        blob = f"{water_career.action} {water_career.action_en}".lower()
        assert any(
            token in blob
            for token in ("物流", "航運", "供應鏈", "logistics", "shipping", "pipeline")
        )

        # Heavy Fire → reduce stage / late-night fire language
        fire_routine = next(lever for lever in routine if lever.element_focus == "Fire")
        fire_blob = f"{fire_routine.action} {fire_routine.action_en}".lower()
        assert any(
            token in fire_blob
            for token in ("刷訊息", "咖啡", "doomscroll", "caffeine", "火花", "火")
        )

    def test_does_not_rewrite_day_master(self):
        result = interpret_bazi_load_balance(ALEX_FIRE_WATER_FIXTURE)
        assert result.day_master == "丙火"
        # Prompt + title still carry the engine Day Master
        assert "丙火" in result.title or "丙火" in result.prompt

    def test_accepts_wrapped_chart_json(self):
        wrapped = {"bazi": ALEX_FIRE_WATER_FIXTURE, "ziwei": {}}
        payload = extract_bazi_payload(wrapped)
        assert payload["day_master"]["stem"] == "丙"
        result = interpret_bazi_load_balance(wrapped)
        assert "Needs Water" in result.flags


class TestSwiftUIStructure:
    """AC3: Output structured for SwiftUI (title, levers[], disclaimers)."""

    def test_swiftui_payload_keys(self):
        result = interpret_alex_fixture()
        payload = result.as_swiftui_payload()
        assert set(payload.keys()) == {"title", "levers", "disclaimers"}
        assert isinstance(payload["title"], str) and payload["title"]
        assert isinstance(payload["levers"], list) and payload["levers"]
        assert isinstance(payload["disclaimers"], list) and payload["disclaimers"]
        for lever in payload["levers"]:
            assert set(lever.keys()) >= {"kind", "label", "action", "element_focus"}
            assert lever["kind"] in {"career", "routine"}

    def test_to_dict_includes_role_and_safety(self):
        result = interpret_alex_fixture()
        data = result.to_dict()
        assert data["role"] == AGENT_ROLE
        assert data["safety_passed"] is True
        assert data["levers"]


class TestSafetyFilter:
    """AC4: Safety filter — no death/illness/fear language."""

    def test_alex_output_passes_safety(self):
        result = interpret_alex_fixture()
        blob = " ".join(
            [
                result.title,
                *[lever.action for lever in result.levers],
                *[lever.label for lever in result.levers],
                *result.disclaimers,
            ]
        )
        assert not is_unsafe(blob)
        assert result.safety_passed is True
        for banned in ("死亡", "重病", "血光", "癌症", "你會死"):
            assert banned not in blob

    def test_injected_fear_language_is_sanitized(self):
        """If composer somehow emitted fear terms, moderation must catch them.

        We simulate by interpreting a fixture then verifying the shared safety
        helpers reject classic fear copy that must never ship.
        """
        from app.ai.safety import moderate_output

        bad = "今年必有死亡之兆，你會得重病，血光之災。"
        mod = moderate_output(bad, locale="zh-TW")
        assert mod.accepted is False
        assert not is_unsafe(mod.text)

        # Load-balancer disclaimers + Alex levers themselves stay clean
        result = interpret_alex_fixture()
        for lever in result.levers:
            assert not is_unsafe(lever.action)
            assert not is_unsafe(lever.action_en)


class TestAlexFireWaterEvalFixture:
    """AC5: Eval set includes Alex Fire/Water fixture."""

    def test_fixture_has_heavy_fire_needs_water(self):
        imb = ALEX_FIRE_WATER_FIXTURE["imbalance"]
        assert "Heavy Fire" in imb["flags"]
        assert "Needs Water" in imb["flags"]
        assert ALEX_FIRE_WATER_FIXTURE["five_elements"]["fire"] == pytest.approx(0.46)
        assert ALEX_FIRE_WATER_FIXTURE["five_elements"]["water"] == pytest.approx(0.08)
        assert ALEX_FIRE_WATER_FIXTURE["day_master"]["label"] == "丙火"

    def test_eval_helper_returns_structured_safe_advice(self):
        result = interpret_alex_fixture(locale="zh-TW")
        assert result.role == AGENT_ROLE
        assert result.flags == ("Heavy Fire", "Needs Water")
        payload = result.as_swiftui_payload()
        assert payload["title"]
        assert len(payload["levers"]) >= 4  # 2 flags × (career + routine)
        assert payload["disclaimers"]
        assert result.safety_passed is True

    def test_english_locale_path(self):
        result = interpret_alex_fixture(locale="en")
        assert result.locale == "en"
        assert any(lever.kind == "career" for lever in result.levers)
        # Primary copy should be English-leaning for en locale
        water = next(lever for lever in result.levers if lever.element_focus == "Water" and lever.kind == "career")
        assert "logistics" in water.action.lower() or "shipping" in water.action.lower()
