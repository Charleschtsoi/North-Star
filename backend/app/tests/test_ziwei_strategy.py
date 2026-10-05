"""NS-58 — ZWDS LLM Domain Strategy Agent (defensive domain strategist).

Acceptance criteria:
  AC1: LLM parses ZWDS JSON (palaces, stars, alerts, time_layers) successfully
  AC2: Translates vulnerabilities (e.g. Di Jie in Career) into concrete
       defensive/offensive maneuvers
  AC3: Response formatted for SwiftUI cards (palace, severity, actions[])
  AC4: Eval fixture: Jordan Career/地劫 case
  AC5: Prompt forbids recomputing star placements
"""

from __future__ import annotations

from app.ai.safety import is_unsafe, moderate_output
from app.ai.ziwei_domain_strategist import (
    AGENT_ROLE,
    JORDAN_CAREER_DIJIE_FIXTURE,
    SYSTEM_PROMPT,
    build_system_prompt,
    build_user_prompt,
    extract_ziwei_payload,
    interpret_jordan_fixture,
    interpret_ziwei_domain_strategy,
    render_domain_strategy_prompt,
)


class TestParseZwdsJson:
    """AC1: LLM parses ZWDS JSON (palaces, stars, alerts, time_layers)."""

    def test_extract_ziwei_from_jordan_wrapper(self):
        ziwei = extract_ziwei_payload(JORDAN_CAREER_DIJIE_FIXTURE)
        assert "palaces" in ziwei
        assert "alerts" in ziwei
        assert "time_layers" in ziwei
        assert ziwei["alerts"][0]["star"] == "地劫"
        assert ziwei["time_layers"]["daxian"]["palace_name"] == "事業"

    def test_extract_accepts_bare_ziwei_subtree(self):
        bare = JORDAN_CAREER_DIJIE_FIXTURE["ziwei"]
        ziwei = extract_ziwei_payload(bare)
        assert ziwei["palaces"][0]["name"] == "事業"
        stars = ziwei["palaces"][0]["stars"]
        assert any(s["name"] == "地劫" for s in stars)

    def test_user_prompt_embeds_palaces_alerts_time_layers(self):
        user = build_user_prompt(JORDAN_CAREER_DIJIE_FIXTURE)
        assert "alerts=" in user
        assert "time_layers=" in user
        assert "ziwei_json=" in user
        assert "地劫" in user
        assert "事業" in user or "Career" in user
        assert "daxian" in user

    def test_interpret_surfaces_parsed_alerts(self):
        result = interpret_jordan_fixture()
        assert result.alerts
        assert result.alerts[0]["star"] == "地劫"
        assert result.alerts[0]["palace"] == "事業"
        assert "palaces" in result.prompt
        assert "time_layers" in result.prompt


class TestTranslateVulnerabilitiesToManeuvers:
    """AC2: Translate Di Jie in Career into defensive/offensive maneuvers."""

    def test_jordan_maps_dijie_career_to_defensive_and_offensive(self):
        result = interpret_jordan_fixture(locale="zh-TW")
        assert len(result.cards) >= 1
        card = result.cards[0]
        assert card.palace in {"事業", "官祿"}
        assert card.star == "地劫"

        kinds = {action.kind for action in card.actions}
        assert kinds == {"defensive", "offensive"}

        defensive = next(a for a in card.actions if a.kind == "defensive")
        offensive = next(a for a in card.actions if a.kind == "offensive")

        def_blob = f"{defensive.detail} {defensive.detail_en}".lower()
        assert any(
            token in def_blob
            for token in ("延後", "創業", "募資", "delay", "startup", "raise")
        )

        off_blob = f"{offensive.detail} {offensive.detail_en}".lower()
        assert any(
            token in off_blob
            for token in ("企業", "結構", "corporate", "structured", "治理")
        )

    def test_does_not_collapse_into_elemental_advice(self):
        result = interpret_jordan_fixture()
        blob = " ".join(
            [
                result.title,
                *[action.detail for card in result.cards for action in card.actions],
                result.prompt,
            ]
        )
        # Prompt explicitly forbids elemental collapse; copy stays palace-named
        assert "Do not give only elemental" in result.prompt or "eight-element" in result.prompt.lower() or "八字" in result.prompt
        assert "事業" in blob or "Career" in blob
        # Must not rewrite as Heavy Fire / Needs Water style
        for banned in ("Heavy Fire", "Needs Water", "補水", "火偏旺"):
            assert banned not in result.title
            for card in result.cards:
                for action in card.actions:
                    assert banned not in action.detail

    def test_accepts_wrapped_chart_json(self):
        wrapped = {"ziwei": JORDAN_CAREER_DIJIE_FIXTURE["ziwei"]}
        result = interpret_ziwei_domain_strategy(wrapped)
        assert result.cards
        assert result.cards[0].star == "地劫"


class TestSwiftUICardStructure:
    """AC3: Response formatted for SwiftUI cards (palace, severity, actions[])."""

    def test_swiftui_payload_keys(self):
        result = interpret_jordan_fixture()
        payload = result.as_swiftui_payload()
        assert set(payload.keys()) == {"cards", "disclaimers"}
        assert isinstance(payload["cards"], list) and payload["cards"]
        assert isinstance(payload["disclaimers"], list) and payload["disclaimers"]
        for card in payload["cards"]:
            assert set(card.keys()) >= {"palace", "severity", "actions"}
            assert card["severity"] in {"high", "medium", "low"}
            assert isinstance(card["actions"], list) and card["actions"]
            for action in card["actions"]:
                assert set(action.keys()) >= {"kind", "label", "detail"}
                assert action["kind"] in {"defensive", "offensive"}

    def test_jordan_career_card_high_severity(self):
        result = interpret_jordan_fixture()
        card = result.cards[0]
        assert card.severity == "high"
        assert card.palace_en == "Career"
        payload = result.as_swiftui_payload()
        assert payload["cards"][0]["palace"] == "事業"
        assert payload["cards"][0]["severity"] == "high"

    def test_to_dict_includes_role_and_safety(self):
        result = interpret_jordan_fixture()
        data = result.to_dict()
        assert data["role"] == AGENT_ROLE
        assert data["safety_passed"] is True
        assert data["cards"]


class TestJordanCareerDijieEvalFixture:
    """AC4: Eval fixture — Jordan Career/地劫 case."""

    def test_fixture_has_career_dijie_daxian_alert(self):
        ziwei = JORDAN_CAREER_DIJIE_FIXTURE["ziwei"]
        alert = ziwei["alerts"][0]
        assert alert["star"] == "地劫"
        assert alert["star_en"] == "Di Jie"
        assert alert["palace"] == "事業"
        assert alert["palace_en"] == "Career"
        assert alert["layer"] == "daxian"
        assert alert["severity"] == "high"
        assert ziwei["time_layers"]["daxian"]["active"] is True
        palace = ziwei["palaces"][0]
        assert palace["domain"] == "career_public_work"
        assert any(s["name"] == "地劫" for s in palace["stars"])

    def test_eval_helper_returns_structured_safe_advice(self):
        result = interpret_jordan_fixture(locale="zh-TW")
        assert result.role == AGENT_ROLE
        assert result.cards[0].palace == "事業"
        assert result.cards[0].star == "地劫"
        payload = result.as_swiftui_payload()
        assert payload["cards"]
        assert len(payload["cards"][0]["actions"]) >= 2
        assert payload["disclaimers"]
        assert result.safety_passed is True
        assert not is_unsafe(
            " ".join(
                [result.title]
                + [a.detail for c in result.cards for a in c.actions]
            )
        )

    def test_english_locale_path(self):
        result = interpret_jordan_fixture(locale="en")
        assert result.locale == "en"
        card = result.cards[0]
        defensive = next(a for a in card.actions if a.kind == "defensive")
        assert "delay" in defensive.detail.lower() or "startup" in defensive.detail.lower()


class TestPromptForbidsRecomputingPlacements:
    """AC5: Prompt forbids recomputing star placements."""

    def test_system_prompt_constant_forbids_recompute(self):
        prompt = build_system_prompt()
        assert prompt == SYSTEM_PROMPT
        assert AGENT_ROLE in prompt
        assert "defensive_domain_strategist" in prompt
        lowered = prompt.lower()
        assert "never recompute" in lowered or "do not recompute" in lowered
        assert "star placement" in lowered or "placements" in lowered
        assert "八字" in prompt or "elemental" in lowered

    def test_full_prompt_embeds_forbid_rules_and_engine_json(self):
        prompt = render_domain_strategy_prompt(JORDAN_CAREER_DIJIE_FIXTURE)
        assert "NEVER recompute" in prompt or "Do not recompute" in prompt
        assert "star" in prompt.lower()
        assert "地劫" in prompt
        assert "事業" in prompt or "Career" in prompt
        assert "recompute_star_placements" in prompt  # from llm_brief.do_not
        # Must instruct translate-only
        assert "Do not recompute star placements" in prompt

    def test_user_prompt_instructs_translate_only(self):
        user = build_user_prompt(JORDAN_CAREER_DIJIE_FIXTURE)
        assert "Do not recompute star placements" in user
        assert "Do not give only elemental" in user
        assert "contrast_with_bazi=" in user


class TestSafetyFilter:
    """Shared NS-40 safety — no death/illness/fear language."""

    def test_jordan_output_passes_safety(self):
        result = interpret_jordan_fixture()
        blob = " ".join(
            [
                result.title,
                *[a.detail for c in result.cards for a in c.actions],
                *[a.label for c in result.cards for a in c.actions],
                *result.disclaimers,
            ]
        )
        assert not is_unsafe(blob)
        assert result.safety_passed is True
        for banned in ("死亡", "重病", "血光", "癌症", "你會死"):
            assert banned not in blob

    def test_injected_fear_language_is_rejected_by_moderation(self):
        bad = "今年必有死亡之兆，你會得重病，血光之災。"
        mod = moderate_output(bad, locale="zh-TW")
        assert mod.accepted is False
        assert not is_unsafe(mod.text)
