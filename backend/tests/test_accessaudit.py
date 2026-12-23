"""Comprehensive unit, security, scoring, report, and API tests for AccessAudit."""

from __future__ import annotations

import json
import pytest

from app.core.security import UrlValidationError, validate_scan_url
from app.reports.json_generator import build_json_report
from app.reports.pdf_generator import build_pdf_report
from app.scanner.alt_text_check import analyze_images
from app.scanner.contrast_check import analyze_contrast, contrast_ratio, suggest_accessible_color
from app.scanner.form_check import analyze_forms
from app.scanner.keyboard_check import analyze_keyboard
from app.scanner.scoring import compute_scores
from app.scanner.wcag_mapper import list_wcag_criteria
from app.schemas.scan import CategoryScoreDTO, IssueDTO, ScanDetailDTO
from datetime import datetime, timezone


def test_ssrf_blocks_loopback_private_and_metadata() -> None:
    for blocked in [
        "http://localhost:8000",
        "http://127.0.0.1/admin",
        "http://169.254.169.254/latest/meta-data/",
        "http://10.0.0.1",
        "http://192.168.1.5",
        "ftp://example.com",
        "https://user:pass@example.com",
        "http://service.internal",
    ]:
        with pytest.raises(UrlValidationError):
            validate_scan_url(blocked, allow_loopback=False, resolve_dns=False)


def test_ssrf_allows_valid_public_url_syntax() -> None:
    assert validate_scan_url("example.com", resolve_dns=False) == "https://example.com"
    assert validate_scan_url("http://127.0.0.1:9999", allow_loopback=True, resolve_dns=False) == "http://127.0.0.1:9999"


def test_alt_text_analyzer_handles_missing_decorative_and_linked() -> None:
    issues, outcomes = analyze_images(
        [
            {"selector": "img.hero", "src": "hero.png", "has_alt": False, "outer_html": '<img class="hero" src="hero.png">'},
            {"selector": "img.divider", "src": "line.png", "has_alt": True, "alt": "", "outer_html": '<img src="line.png" alt="">'},
            {"selector": "img.btn", "src": "go.png", "has_alt": True, "alt": "", "in_link_or_button": True, "outer_html": '<img src="go.png" alt="">'},
            {"selector": "img.raw", "src": "IMG_1234.jpg", "has_alt": True, "alt": "IMG_1234.jpg", "outer_html": '<img src="IMG_1234.jpg" alt="IMG_1234.jpg">'},
        ]
    )
    rule_ids = {i["rule_id"] for i in issues}
    assert "img-missing-alt" in rule_ids
    assert "linked-image-empty-alt" in rule_ids
    assert "img-suspicious-alt" in rule_ids
    assert sum(1 for o in outcomes if o["outcome"] == "pass") == 1


def test_contrast_ratio_and_suggestions() -> None:
    assert round(contrast_ratio((0, 0, 0), (255, 255, 255)), 1) == 21.0
    assert contrast_ratio((148, 163, 184), (255, 255, 255)) < 4.5
    suggested = suggest_accessible_color((148, 163, 184), (255, 255, 255), target_ratio=4.5)
    assert suggested.startswith("#") and len(suggested) == 7

    issues, outcomes = analyze_contrast(
        [
            {
                "selector": "p.muted",
                "text": "Low contrast text",
                "color": "rgb(180, 180, 180)",
                "background_color": "rgb(255, 255, 255)",
                "font_size_px": 14,
                "font_weight": 400,
            },
            {
                "selector": "h1.title",
                "text": "Strong contrast",
                "color": "rgb(11, 31, 58)",
                "background_color": "rgb(255, 255, 255)",
                "font_size_px": 32,
                "font_weight": 700,
            },
            {
                "selector": "p.banner",
                "text": "Over image",
                "color": "rgb(255, 255, 255)",
                "background_color": "rgb(255, 255, 255)",
                "has_background_image": True,
                "font_size_px": 16,
                "font_weight": 400,
            },
        ]
    )
    assert any(i["rule_id"] == "color-contrast-aa" and i["fix_type"] == "verified" for i in issues)
    assert any(i["confidence"] == "inconclusive" for i in issues)
    assert any(o["outcome"] == "pass" for o in outcomes)


def test_form_analyzer_flags_unlabelled_and_passes_labelled() -> None:
    issues, outcomes = analyze_forms(
        [
            {"selector": "input#email", "tag": "input", "type": "email", "id": "email", "placeholder": "Email"},
            {"selector": "input#name", "tag": "input", "type": "text", "id": "name", "label_for_text": "Full Name"},
            {"selector": "input#token", "tag": "input", "type": "hidden"},
            {"selector": "button.icon", "tag": "button", "type": "button"},
        ]
    )
    rule_ids = {i["rule_id"] for i in issues}
    assert "form-control-unlabelled" in rule_ids
    assert "button-name-missing" in rule_ids
    assert sum(1 for o in outcomes if o["outcome"] == "pass") == 1


def test_keyboard_analyzer_detects_trap_and_focus() -> None:
    issues, _ = analyze_keyboard(
        {
            "visited": [{"selector": "a.nav", "has_visible_focus": False, "outline": "0px none", "box_shadow": "none"}],
            "trap_selector": "div#modal",
            "positive_tabindex": ["input#jump"],
            "clickable_non_interactive": [{"selector": "div.card", "tag": "div", "outer_html": '<div onclick="go()">Go</div>'}],
        }
    )
    rule_ids = {i["rule_id"] for i in issues}
    assert {"keyboard-focus-trap", "focus-indicator-missing", "positive-tabindex", "clickable-non-interactive"} <= rule_ids


def test_scoring_excludes_incomplete_from_passes() -> None:
    overall, breakdown = compute_scores(
        issues=[],
        outcomes=[
            {"category": "Contrast", "outcome": "incomplete"},
            {"category": "Alt Text", "outcome": "manual_review"},
        ],
    )
    assert overall is None
    assert all(c["passed"] == 0 for c in breakdown)


def test_wcag_catalog_and_report_exporters() -> None:
    criteria = list_wcag_criteria()
    ids = {c["id"] for c in criteria}
    assert {"1.1.1", "1.4.3", "2.1.2", "2.4.7", "3.3.2", "4.1.2"} <= ids

    scan = ScanDetailDTO(
        id="12345678-1234-1234-1234-1234567890ab",
        requested_url="https://example.com",
        final_url="https://example.com/",
        page_title="Example Domain",
        status="completed",
        score_overall=82,
        total_violations=1,
        critical_count=1,
        passed_count=4,
        created_at=datetime.now(timezone.utc),
        completed_at=datetime.now(timezone.utc),
        score_breakdown=[
            CategoryScoreDTO(category="Alt Text", score=50, passed=1, failed=1, incomplete=0, manual_review=0, weight=0.25)
        ],
        issues=[
            IssueDTO(
                id=1,
                source="alt_text",
                rule_id="img-missing-alt",
                title="Image missing alt attribute",
                description="Missing alt attribute.",
                severity="critical",
                confidence="confirmed",
                wcag_criterion="1.1.1",
                wcag_level="A",
                selector="img.hero",
                after_code='<img src="hero.png" alt="Hero banner">',
                fix_type="illustrative",
            )
        ],
    )
    raw_json = build_json_report(scan)
    parsed = json.loads(raw_json.decode("utf-8"))
    assert parsed["scan"]["score_overall"] == 82

    raw_pdf = build_pdf_report(scan)
    assert raw_pdf.startswith(b"%PDF")
    assert len(raw_pdf) > 1000
