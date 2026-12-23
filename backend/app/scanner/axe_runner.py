"""Optional axe-core script injection and result normalization."""

from __future__ import annotations

from pathlib import Path
from typing import Any

from app.core.config import get_settings
from app.scanner.wcag_mapper import map_axe_tags_to_wcag

DEFAULT_AXE_PATH = Path(__file__).resolve().parent / "vendor" / "axe.min.js"

IMPACT_TO_SEVERITY: dict[str, str] = {
    "critical": "critical",
    "serious": "serious",
    "moderate": "moderate",
    "minor": "minor",
}


def resolve_axe_script_path() -> Path | None:
    """Return path to bundled axe.min.js if available."""
    settings = get_settings()
    if settings.axe_script_path:
        custom = Path(settings.axe_script_path)
        if custom.is_file():
            return custom
    if DEFAULT_AXE_PATH.is_file():
        return DEFAULT_AXE_PATH
    return None


def run_axe_on_page(page: Any) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    """Inject and execute axe-core against the rendered Playwright page.

    Skips rules already covered in greater depth by custom analyzers
    (color-contrast, image-alt, label) to avoid duplicate inflation while
    capturing ARIA, headings, landmarks, lang, link-name, etc.
    """
    script_path = resolve_axe_script_path()
    if script_path is None:
        return [], []

    try:
        axe_source = script_path.read_text(encoding="utf-8")
        page.add_script_tag(content=axe_source)
        result = page.evaluate(
            """async () => {
                if (!window.axe) return null;
                return await window.axe.run(document, {
                    runOnly: {
                        type: 'tag',
                        values: ['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa', 'wcag22aa']
                    },
                    resultTypes: ['violations', 'passes', 'incomplete']
                });
            }"""
        )
    except Exception:
        return [], []

    if not result:
        return [], []

    skip_rules = {"color-contrast", "image-alt", "label", "button-name"}
    issues: list[dict[str, Any]] = []
    outcomes: list[dict[str, Any]] = []

    for violation in result.get("violations", []):
        rule_id = violation.get("id", "axe-rule")
        if rule_id in skip_rules:
            continue
        tags = violation.get("tags", [])
        wcag_id, wcag_level = map_axe_tags_to_wcag(tags)
        severity = IMPACT_TO_SEVERITY.get(str(violation.get("impact") or "moderate").lower(), "moderate")
        help_text = violation.get("help") or rule_id
        desc = violation.get("description") or help_text
        help_url = violation.get("helpUrl") or ""

        nodes = violation.get("nodes") or [{}]
        for node in nodes[:10]:
            target_list = node.get("target") or []
            selector = ", ".join(str(t) for t in target_list) if target_list else None
            html = (node.get("html") or "")[:320]
            failure_summary = (node.get("failureSummary") or "").strip()

            issues.append(
                {
                    "source": "axe",
                    "rule_id": rule_id,
                    "title": help_text,
                    "description": f"{desc} {failure_summary}".strip(),
                    "severity": severity,
                    "confidence": "confirmed",
                    "wcag_criterion": wcag_id,
                    "wcag_level": wcag_level,
                    "selector": selector,
                    "evidence": {"help_url": help_url, "tags": tags[:6]},
                    "before_code": html or None,
                    "after_code": f"/* Resolve WCAG {wcag_id}: {help_text} */" if html else None,
                    "fix_explanation": failure_summary or f"Review rule '{rule_id}' at {help_url}.",
                    "fix_type": "illustrative",
                }
            )
            outcomes.append(
                {
                    "category": "ARIA & Semantics",
                    "wcag_criterion": wcag_id,
                    "check_name": help_text,
                    "outcome": "fail",
                    "details": selector or rule_id,
                }
            )

    for passed in result.get("passes", []):
        rule_id = passed.get("id", "axe-pass")
        if rule_id in skip_rules:
            continue
        wcag_id, _ = map_axe_tags_to_wcag(passed.get("tags", []))
        outcomes.append(
            {
                "category": "ARIA & Semantics",
                "wcag_criterion": wcag_id,
                "check_name": passed.get("help") or rule_id,
                "outcome": "pass",
                "details": f"{len(passed.get('nodes') or [])} element(s) passed.",
            }
        )

    for inc in result.get("incomplete", []):
        rule_id = inc.get("id", "axe-incomplete")
        if rule_id in skip_rules:
            continue
        wcag_id, _ = map_axe_tags_to_wcag(inc.get("tags", []))
        outcomes.append(
            {
                "category": "ARIA & Semantics",
                "wcag_criterion": wcag_id,
                "check_name": inc.get("help") or rule_id,
                "outcome": "incomplete",
                "details": f"{len(inc.get('nodes') or [])} element(s) require manual verification.",
            }
        )

    return issues, outcomes
