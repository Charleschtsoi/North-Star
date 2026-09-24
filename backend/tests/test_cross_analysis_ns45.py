"""NS-45 — 雙盤 cross-analysis AI reports (Phase 2).

Acceptance criteria:
  AC1: 雙盤對照 UI with shared theme highlights
  AC2: AI unified themes: 財運/事業/感情/健康
  AC3: When systems diverge, show both perspectives
  AC4: Premium-gated
"""

from __future__ import annotations

from datetime import datetime, timedelta, timezone
from pathlib import Path
from uuid import UUID

import pytest
from fastapi.testclient import TestClient

from app.ai.cross_analysis import (
    THEMES,
    CrossAnalysisPremiumRequired,
    CrossChartContext,
    ThemeSignal,
    compose_theme_report,
    infer_polarity,
    run_cross_analysis,
    signals_diverge,
)
from app.ai.prompts import prompt_injects_context, render_cross_analysis_prompt
from app.ai.rag.retrieve import reset_rag_index
from app.main import create_app
from app.services.entitlements import get_entitlement_repo, reset_entitlement_repo

REPO_ROOT = Path(__file__).resolve().parents[2]
IOS = REPO_ROOT / "ios" / "NorthStar"
IOS_TESTS = REPO_ROOT / "ios" / "NorthStarTests"


@pytest.fixture(autouse=True)
def _reset_state():
    reset_entitlement_repo()
    reset_rag_index()
    yield
    reset_entitlement_repo()
    reset_rag_index()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


def _login(client: TestClient, sub: str = "ns45-user") -> tuple[str, UUID]:
    resp = client.post(
        "/auth/apple",
        json={"identity_token": f"mock.{sub}.{sub}@privaterelay.appleid.com"},
    )
    assert resp.status_code == 200, resp.text
    body = resp.json()
    return body["access_token"], UUID(body["user"]["id"])


def _auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def _grant_premium(user_id: UUID) -> None:
    until = datetime.now(timezone.utc) + timedelta(days=30)
    get_entitlement_repo().set_premium_until(user_id, until)


SAMPLE_CTX = CrossChartContext(
    day_master="壬水",
    pillars_summary="甲子 丙寅 壬午 庚戌",
    shishen_summary="正財、食神",
    day_master_strength="偏強",
    wuxing_balance="水旺土弱",
    ming_gong_stars="紫微天府",
    cai_bo="武曲化祿",
    guan_lu="天機",
    fu_qi="太陰化忌",
    ji_e="廉貞",
    dual_identity="壬水 · 紫微天府",
)


# --- AC2: AI unified themes 財運/事業/感情/健康 ---


class TestUnifiedThemes:
    def test_four_themes_always_present(self):
        result = run_cross_analysis(
            user_id=UUID("00000000-0000-4000-8000-000000000045"),
            ctx=SAMPLE_CTX,
            is_premium=True,
        )
        assert [t.theme for t in result.themes] == list(THEMES)
        assert set(THEMES) == {"財運", "事業", "感情", "健康"}

    def test_unified_copy_mentions_theme_and_dual_systems(self):
        result = run_cross_analysis(
            user_id=UUID("00000000-0000-4000-8000-000000000046"),
            ctx=SAMPLE_CTX,
            is_premium=True,
        )
        for theme in result.themes:
            assert theme.theme in theme.unified_zh
            assert "八字" in theme.unified_zh or "BaZi" in theme.unified_en
            assert "紫微" in theme.unified_zh
            assert theme.unified_en

    def test_prompt_injects_chart_and_themes(self):
        prompt = render_cross_analysis_prompt(
            day_master="壬水",
            ming_gong_stars="紫微天府",
            cai_bo="武曲化祿",
            dual_identity="壬水 · 紫微天府",
            themes=[
                {
                    "theme": "財運",
                    "bazi_signal": "正財",
                    "ziwei_signal": "武曲化祿",
                    "bazi_polarity": "supportive",
                    "ziwei_polarity": "supportive",
                }
            ],
            locale="zh-TW",
            rag_context="sample",
        )
        assert prompt_injects_context(
            prompt,
            day_master="壬水",
            ming="紫微天府",
            cai="武曲化祿",
        )
        assert "財運" in prompt
        assert "雙盤" in prompt or "cross-analysis" in prompt.lower()


# --- AC3: When systems diverge, show both perspectives ---


class TestConflictDetection:
    def test_signals_diverge_helper(self):
        assert signals_diverge("supportive", "challenging")
        assert signals_diverge("challenging", "supportive")
        assert not signals_diverge("supportive", "supportive")
        assert not signals_diverge("neutral", "supportive")

    def test_infer_polarity_marks(self):
        assert infer_polarity("武曲化祿") == "supportive"
        assert infer_polarity("太陰化忌") == "challenging"
        assert infer_polarity("天機") == "neutral"

    def test_diverged_theme_exposes_both_perspectives(self):
        signal = ThemeSignal(
            theme="感情",
            bazi_signal="正財旺相",
            ziwei_signal="夫妻宮：太陰化忌",
            bazi_polarity="supportive",
            ziwei_polarity="challenging",
        )
        report = compose_theme_report(signal, SAMPLE_CTX)
        assert report.diverged is True
        assert "八字" in report.bazi_perspective_zh
        assert "紫微" in report.ziwei_perspective_zh
        assert "不同" in report.unified_zh or "分歧" in report.unified_zh or "視角" in report.unified_zh

    def test_aligned_theme_not_diverged(self):
        signal = ThemeSignal(
            theme="財運",
            bazi_signal="正財得祿",
            ziwei_signal="財帛宮：武曲化祿",
            bazi_polarity="supportive",
            ziwei_polarity="supportive",
        )
        report = compose_theme_report(signal, SAMPLE_CTX)
        assert report.diverged is False
        assert any("同頻" in h for h in report.shared_highlights)

    def test_service_flags_divergence_with_explicit_signals(self):
        """Explicit supportive 八字 + challenging 紫微 → diverged perspectives."""
        signals = [
            ThemeSignal(
                theme="財運",
                bazi_signal="正財得祿",
                ziwei_signal="財帛宮：武曲化祿",
                bazi_polarity="supportive",
                ziwei_polarity="supportive",
            ),
            ThemeSignal(
                theme="事業",
                bazi_signal="正官",
                ziwei_signal="官祿宮：天機",
                bazi_polarity="neutral",
                ziwei_polarity="neutral",
            ),
            ThemeSignal(
                theme="感情",
                bazi_signal="正財旺相",
                ziwei_signal="夫妻宮：太陰化忌",
                bazi_polarity="supportive",
                ziwei_polarity="challenging",
            ),
            ThemeSignal(
                theme="健康",
                bazi_signal="日主偏強",
                ziwei_signal="疾厄宮：廉貞",
                bazi_polarity="supportive",
                ziwei_polarity="neutral",
            ),
        ]
        result = run_cross_analysis(
            user_id=UUID("00000000-0000-4000-8000-000000000047"),
            ctx=SAMPLE_CTX,
            signals=signals,
            is_premium=True,
        )
        by_theme = {t.theme: t for t in result.themes}
        assert by_theme["感情"].diverged is True
        assert "感情" in result.diverged_themes
        assert by_theme["感情"].bazi_perspective_zh
        assert by_theme["感情"].ziwei_perspective_zh
        assert by_theme["財運"].diverged is False


# --- AC4: Premium-gated ---


class TestPremiumGate:
    def test_service_rejects_free(self):
        with pytest.raises(CrossAnalysisPremiumRequired):
            run_cross_analysis(
                user_id=UUID("00000000-0000-4000-8000-000000000048"),
                ctx=SAMPLE_CTX,
                is_premium=False,
            )

    def test_api_free_returns_402(self, client: TestClient):
        token, _ = _login(client, "ns45-free")
        resp = client.post(
            "/ai/cross-analysis",
            headers=_auth(token),
            json={
                "day_master": "壬水",
                "ming_gong_stars": "紫微天府",
                "dual_identity": "壬水 · 紫微天府",
            },
        )
        assert resp.status_code == 402, resp.text
        detail = resp.json()["detail"]
        assert detail["feature"] == "cross_analysis"
        assert detail["code"] == "cross_analysis_premium_required"

    def test_api_premium_returns_report(self, client: TestClient):
        token, user_id = _login(client, "ns45-prem")
        _grant_premium(user_id)
        resp = client.post(
            "/ai/cross-analysis",
            headers=_auth(token),
            json={
                "day_master": "壬水",
                "pillars_summary": "甲子 丙寅 壬午 庚戌",
                "shishen_summary": "正財",
                "ming_gong_stars": "紫微天府",
                "cai_bo": "武曲化祿",
                "guan_lu": "天機",
                "fu_qi": "太陰化忌",
                "ji_e": "廉貞",
                "dual_identity": "壬水 · 紫微天府",
                "locale": "zh-TW",
            },
        )
        assert resp.status_code == 200, resp.text
        body = resp.json()
        assert body["grounded"] is True
        assert body["safety_passed"] is True
        assert len(body["themes"]) == 4
        assert [t["theme"] for t in body["themes"]] == list(THEMES)
        assert "bazi" in body["systems_cited"]
        assert "ziwei" in body["systems_cited"]
        assert body["dual_identity"]
        assert "財運" in body["summary"] or "【財運】" in body["summary"]

    def test_api_accepts_explicit_theme_signals(self, client: TestClient):
        token, user_id = _login(client, "ns45-signals")
        _grant_premium(user_id)
        resp = client.post(
            "/ai/cross-analysis",
            headers=_auth(token),
            json={
                "day_master": "甲木",
                "ming_gong_stars": "天機",
                "themes": [
                    {
                        "theme": "財運",
                        "bazi_signal": "偏財旺",
                        "ziwei_signal": "財帛：貪狼化忌",
                        "bazi_polarity": "supportive",
                        "ziwei_polarity": "challenging",
                    },
                    {
                        "theme": "事業",
                        "bazi_signal": "正官",
                        "ziwei_signal": "官祿：紫微",
                    },
                    {
                        "theme": "感情",
                        "bazi_signal": "正財",
                        "ziwei_signal": "夫妻：天同",
                    },
                    {
                        "theme": "健康",
                        "bazi_signal": "日主偏強",
                        "ziwei_signal": "疾厄：天梁",
                    },
                ],
            },
        )
        assert resp.status_code == 200, resp.text
        themes = {t["theme"]: t for t in resp.json()["themes"]}
        assert themes["財運"]["diverged"] is True
        assert themes["財運"]["bazi_perspective_zh"]
        assert themes["財運"]["ziwei_perspective_zh"]


# --- AC1: 雙盤對照 UI with shared theme highlights (iOS source contracts) ---


class TestDualCompareUI:
    def test_cross_analysis_view_exists(self):
        path = IOS / "Views" / "CrossAnalysisView.swift"
        assert path.is_file(), "CrossAnalysisView.swift missing"
        src = path.read_text(encoding="utf-8")
        assert "shared_highlights" in src or "sharedHighlights" in src
        assert "財運" in src
        assert "事業" in src
        assert "感情" in src
        assert "健康" in src
        assert "八字" in src and "紫微" in src
        assert "diverged" in src or "視角分歧" in src or "双方" in src or "雙方" in src

    def test_chart_home_entry_and_paywall(self):
        home = (IOS / "Views" / "ChartHomeView.swift").read_text(encoding="utf-8")
        assert "CrossAnalysisView" in home or "雙盤對讀" in home
        view = (IOS / "Views" / "CrossAnalysisView.swift").read_text(encoding="utf-8")
        assert "SoftPaywallView" in view
        assert "crossAnalysis" in view or "cross_analysis" in view

    def test_dto_store_client_wired(self):
        dto = (IOS / "Networking" / "CrossAnalysisDTO.swift").read_text(encoding="utf-8")
        assert "cross-analysis" in dto or "CrossAnalysis" in dto
        store = (IOS / "Stores" / "CrossAnalysisStore.swift").read_text(encoding="utf-8")
        assert "CrossAnalysisStore" in store
        client = (IOS / "Networking" / "APIClient.swift").read_text(encoding="utf-8")
        assert "cross-analysis" in client or "fetchCrossAnalysis" in client or "crossAnalysis" in client

    def test_shared_highlights_in_api_payload(self, client: TestClient):
        token, user_id = _login(client, "ns45-hl")
        _grant_premium(user_id)
        resp = client.post(
            "/ai/cross-analysis",
            headers=_auth(token),
            json={
                "day_master": "壬水",
                "ming_gong_stars": "紫微天府",
                "cai_bo": "武曲化祿",
                "fu_qi": "太陰化忌",
            },
        )
        assert resp.status_code == 200
        for theme in resp.json()["themes"]:
            assert theme["shared_highlights"]
            assert any("財帛" in h or "官祿" in h or "夫妻" in h or "疾厄" in h or "日主" in h or "命宮" in h or "同頻" in h or "分歧" in h or "對照" in h for h in theme["shared_highlights"])

    def test_ios_unit_tests_present(self):
        path = IOS_TESTS / "CrossAnalysisTests.swift"
        assert path.is_file()
        src = path.read_text(encoding="utf-8")
        assert "財運" in src
        assert "cross_analysis" in src or "crossAnalysis" in src
