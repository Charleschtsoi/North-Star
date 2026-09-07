"""NS-38 — AI star/palace interpretation cards.

Acceptance criteria:
  AC1: Tap star/palace → bottom sheet with AI text (iOS sheets + API)
  AC2: Prompt injects star + palace + brightness + 四化 context
  AC3: Tone modern/philosophical; bilingual-ready (zh-TW + en)
  AC4: Safety filter: no death/illness/fear predictions
  AC5: Cache repeated explanations
"""

from __future__ import annotations

from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.ai.cache import reset_interpretation_cache
from app.ai.prompts import prompt_injects_context, render_palace_prompt, render_star_prompt
from app.ai.safety import is_unsafe, sanitize_interpretation
from app.ai.service import interpret_palace, interpret_star
from app.main import create_app

REPO_ROOT = Path(__file__).resolve().parents[2]
IOS = REPO_ROOT / "ios" / "NorthStar"
IOS_TESTS = REPO_ROOT / "ios" / "NorthStarTests"


@pytest.fixture(autouse=True)
def _reset_ai_cache():
    reset_interpretation_cache()
    yield
    reset_interpretation_cache()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


class TestPromptInjection:
    def test_star_prompt_injects_star_palace_brightness_sihua(self):
        prompt = render_star_prompt(
            star_name_zh="紫微",
            palace_name_zh="命宮",
            palace_branch_zh="午",
            brightness_zh="廟",
            sihua_kind_zh="化祿",
            locale="zh-TW",
        )
        assert prompt_injects_context(
            prompt,
            star="紫微",
            palace="命宮",
            branch="午",
            brightness="廟",
            sihua="化祿",
        )
        assert "philosophical" in prompt.lower()
        assert "Traditional Chinese" in prompt or "繁體" in prompt

    def test_palace_prompt_injects_context(self):
        prompt = render_palace_prompt(
            palace_name_zh="夫妻",
            palace_branch_zh="卯",
            stars_summary="貪狼、化忌",
            brightness_zh="旺",
            sihua_kind_zh="化忌",
            locale="en",
        )
        assert "夫妻" in prompt
        assert "卯" in prompt
        assert "旺" in prompt
        assert "化忌" in prompt
        assert "English" in prompt


class TestSafetyFilter:
    def test_blocks_death_and_illness(self):
        assert is_unsafe("今年必有死亡之兆")
        assert is_unsafe("你會得重病")
        assert is_unsafe("blood light 血光之災")
        assert not is_unsafe("先照顧自己的節奏")

    def test_sanitize_falls_back(self):
        cleaned = sanitize_interpretation("小心死亡與癌症", locale="zh-TW")
        assert not is_unsafe(cleaned)
        assert "死亡" not in cleaned
        assert "癌症" not in cleaned


class TestInterpretationService:
    def test_star_card_tone_and_bilingual(self):
        result = interpret_star(
            star_name_zh="天機",
            palace_name_zh="遷移",
            palace_branch_zh="申",
            brightness_zh="得",
            sihua_kind_zh="化權",
            locale="zh-TW",
        )
        assert result.safety_passed
        assert not result.cached
        assert "天機" in result.text_zh
        assert "遷移" in result.text_zh
        assert "得" in result.text_zh
        assert "化權" in result.text_zh or "權" in result.text_zh
        assert "判決" in result.text_zh or "地圖" in result.text_zh
        assert result.text_en
        assert any(
            token in result.text_en
            for token in ("天機", "遷移", "palace", "map", "tempo", "Hua")
        )

    def test_cache_repeated_explanations(self):
        kwargs = dict(
            star_name_zh="紫微",
            palace_name_zh="命宮",
            palace_branch_zh="午",
            brightness_zh="廟",
            sihua_kind_zh=None,
            locale="zh-TW",
        )
        first = interpret_star(**kwargs)
        second = interpret_star(**kwargs)
        assert not first.cached
        assert second.cached
        assert first.text_zh == second.text_zh
        assert first.cache_key == second.cache_key

    def test_palace_card(self):
        result = interpret_palace(
            palace_name_zh="財帛",
            palace_branch_zh="子",
            stars_summary="武曲、化祿",
            brightness_zh="旺",
            sihua_kind_zh="化祿",
            locale="zh-TW",
        )
        assert "財帛" in result.text_zh
        assert result.safety_passed


class TestInterpretationAPI:
    def test_star_endpoint(self, client: TestClient):
        payload = {
            "target": "star",
            "star_name_zh": "紫微",
            "palace_name_zh": "命宮",
            "palace_branch_zh": "午",
            "brightness_zh": "廟",
            "sihua_kind_zh": "化科",
            "locale": "zh-TW",
        }
        resp = client.post("/ai/interpret", json=payload)
        assert resp.status_code == 200, resp.text
        body = resp.json()
        assert body["target"] == "star"
        assert body["safety_passed"] is True
        assert body["cached"] is False
        assert "紫微" in body["text"]
        assert "命宮" in body["prompt_excerpt"]
        assert "廟" in body["prompt_excerpt"]
        assert "化科" in body["prompt_excerpt"]
        assert body["text_en"]

        again = client.post("/ai/interpret", json=payload)
        assert again.json()["cached"] is True

    def test_palace_endpoint_en(self, client: TestClient):
        resp = client.post(
            "/ai/interpret",
            json={
                "target": "palace",
                "palace_name_zh": "事業",
                "palace_branch_zh": "戌",
                "stars_summary": "七殺",
                "brightness_zh": "平",
                "locale": "en",
            },
        )
        assert resp.status_code == 200, resp.text
        body = resp.json()
        assert body["target"] == "palace"
        assert body["text"] == body["text_en"]
        assert "事業" in body["prompt_excerpt"]

    def test_star_requires_name(self, client: TestClient):
        resp = client.post(
            "/ai/interpret",
            json={
                "target": "star",
                "palace_name_zh": "命宮",
                "palace_branch_zh": "午",
            },
        )
        assert resp.status_code == 422


class TestIOSContracts:
    def test_sheets_load_ai_text(self):
        view = (IOS / "Views" / "ZiWeiPalaceGridView.swift").read_text(encoding="utf-8")
        assert "StarDetailSheet" in view
        assert "PalaceAnalysisSheet" in view
        assert "InterpretationCardLoader" in view

        networking = (IOS / "Networking" / "APIClient.swift").read_text(encoding="utf-8")
        assert "ai/interpret" in networking

        dto = IOS / "Networking" / "InterpretationDTO.swift"
        assert dto.exists()
        dto_text = dto.read_text(encoding="utf-8")
        assert "textZh" in dto_text

        service = (IOS / "Services" / "InterpretationService.swift").read_text(
            encoding="utf-8"
        )
        assert "cache" in service.lower() or "Cache" in service

        tests = (IOS_TESTS / "StarPalaceInterpretationTests.swift").read_text(
            encoding="utf-8"
        )
        assert "NS-38" in tests
