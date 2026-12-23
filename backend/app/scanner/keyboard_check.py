"""Bounded keyboard accessibility, focus visibility, and trap analyzer."""

from __future__ import annotations

from typing import Any


def analyze_keyboard(data: dict[str, Any]) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    """Evaluate bounded keyboard traversal trace and static focus risks."""
    issues: list[dict[str, Any]] = []
    outcomes: list[dict[str, Any]] = []

    visited: list[dict[str, Any]] = data.get("visited") or []
    trap_selector: str | None = data.get("trap_selector")
    positive_tabindex: list[str] = data.get("positive_tabindex") or []
    clickable_non_interactive: list[dict[str, Any]] = data.get("clickable_non_interactive") or []

    # 1. Keyboard trap detection (WCAG 2.1.2)
    if trap_selector:
        issues.append(
            {
                "source": "keyboard",
                "rule_id": "keyboard-focus-trap",
                "title": "Potential keyboard focus trap detected",
                "description": (
                    f"Focus repeatedly remained on '{trap_selector}' across consecutive Tab "
                    "and Shift+Tab presses without advancing."
                ),
                "severity": "critical",
                "confidence": "confirmed",
                "wcag_criterion": "2.1.2",
                "wcag_level": "A",
                "selector": trap_selector,
                "evidence": {"trap_selector": trap_selector, "tab_steps": len(visited)},
                "before_code": f"/* Component {trap_selector} intercepts Tab / blocks focus escape */",
                "after_code": (
                    "/* Allow natural Tab order and close dialogs on Escape:\n"
                    "element.addEventListener('keydown', (e) => {\n"
                    "  if (e.key === 'Escape') closeDialogAndRestoreFocus();\n"
                    "}); */"
                ),
                "fix_explanation": (
                    "Ensure keyboard focus can always move out of the component using Tab, "
                    "Shift+Tab, or Escape, and restore focus to the trigger when closing modals."
                ),
                "fix_type": "illustrative",
            }
        )
        outcomes.append(
            {
                "category": "Keyboard & Focus",
                "wcag_criterion": "2.1.2",
                "check_name": "No keyboard focus trap",
                "outcome": "fail",
                "details": trap_selector,
            }
        )
    elif visited:
        outcomes.append(
            {
                "category": "Keyboard & Focus",
                "wcag_criterion": "2.1.2",
                "check_name": "No keyboard focus trap",
                "outcome": "pass",
                "details": f"Traversed {len(visited)} focus stops without trap.",
            }
        )

    # 2. Missing visible focus indicators (WCAG 2.4.7)
    missing_focus_stops = [
        item for item in visited if not item.get("has_visible_focus", True)
    ]
    seen_focus: set[str] = set()
    for stop in missing_focus_stops:
        sel = stop.get("selector") or "element"
        if sel in seen_focus:
            continue
        seen_focus.add(sel)
        issues.append(
            {
                "source": "keyboard",
                "rule_id": "focus-indicator-missing",
                "title": "Missing or subtle keyboard focus indicator",
                "description": (
                    f"Element '{sel}' did not show a clear outline, box-shadow, or border "
                    "change when focused via Tab."
                ),
                "severity": "serious",
                "confidence": "manual_review",
                "wcag_criterion": "2.4.7",
                "wcag_level": "AA",
                "selector": sel,
                "evidence": {
                    "outline": stop.get("outline"),
                    "box_shadow": stop.get("box_shadow"),
                },
                "before_code": f"{sel}:focus {{\n  outline: none;\n}}",
                "after_code": (
                    f"{sel}:focus-visible {{\n"
                    "  outline: 2px solid #2563EB;\n"
                    "  outline-offset: 2px;\n"
                    "}"
                ),
                "fix_explanation": (
                    "Avoid removing default focus outlines without supplying an obvious, "
                    "high-contrast :focus-visible style."
                ),
                "fix_type": "illustrative",
            }
        )
    if visited:
        outcomes.append(
            {
                "category": "Keyboard & Focus",
                "wcag_criterion": "2.4.7",
                "check_name": "Visible focus indicator on Tab stops",
                "outcome": "manual_review" if seen_focus else "pass",
                "details": (
                    f"{len(seen_focus)} stop(s) need focus indicator review."
                    if seen_focus
                    else "All inspected stops displayed a focus indicator."
                ),
            }
        )

    # 3. Positive tabindex anti-pattern
    for sel in positive_tabindex[:10]:
        issues.append(
            {
                "source": "keyboard",
                "rule_id": "positive-tabindex",
                "title": "Positive tabindex disrupts natural focus order",
                "description": (
                    f"Element '{sel}' uses a positive tabindex (> 0), which overrides the "
                    "document's logical keyboard order."
                ),
                "severity": "moderate",
                "confidence": "confirmed",
                "wcag_criterion": "2.1.1",
                "wcag_level": "A",
                "selector": sel,
                "evidence": {"selector": sel},
                "before_code": f'<{sel.split("#")[0].split(".")[0] or "div"} tabindex="1">',
                "after_code": f'<{sel.split("#")[0].split(".")[0] or "div"} tabindex="0">',
                "fix_explanation": "Use DOM order with tabindex=\"0\" (or native buttons/links) instead of positive tabindex values.",
                "fix_type": "illustrative",
            }
        )

    # 4. Non-interactive clickable elements (div/span with click handler or cursor pointer)
    for item in clickable_non_interactive[:10]:
        sel = item.get("selector") or "div"
        snippet = (item.get("outer_html") or f"<{sel}>")[:280]
        issues.append(
            {
                "source": "keyboard",
                "rule_id": "clickable-non-interactive",
                "title": "Clickable element may not be keyboard operable",
                "description": (
                    "A non-semantic element (e.g., <div> or <span>) appears clickable "
                    "without native keyboard role or tabindex."
                ),
                "severity": "serious",
                "confidence": "manual_review",
                "wcag_criterion": "2.1.1",
                "wcag_level": "A",
                "selector": sel,
                "evidence": {"tag": item.get("tag")},
                "before_code": snippet,
                "after_code": '<button type="button" onclick="handleAction()">Action label</button>',
                "fix_explanation": (
                    "Prefer semantic <button> or <a> elements, or add role=\"button\", "
                    "tabindex=\"0\", and Enter/Space keyboard handlers."
                ),
                "fix_type": "illustrative",
            }
        )

    return issues, outcomes
