"""WCAG 2.2 AA criterion catalog and rule-to-criterion mapper."""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any


@dataclass(frozen=True)
class WcagCriterion:
    id: str
    title: str
    level: str
    principle: str
    summary: str
    category: str


WCAG_CRITERIA: dict[str, WcagCriterion] = {
    "1.1.1": WcagCriterion(
        id="1.1.1",
        title="Non-text Content",
        level="A",
        principle="Perceivable",
        summary="All meaningful non-text content must have a text alternative that serves the equivalent purpose.",
        category="Alt Text",
    ),
    "1.3.1": WcagCriterion(
        id="1.3.1",
        title="Info and Relationships",
        level="A",
        principle="Perceivable",
        summary="Information, structure, and relationships conveyed visually must be programmatically determinable.",
        category="ARIA & Semantics",
    ),
    "1.4.3": WcagCriterion(
        id="1.4.3",
        title="Contrast (Minimum)",
        level="AA",
        principle="Perceivable",
        summary="Text must have a contrast ratio of at least 4.5:1 (or 3:1 for large text).",
        category="Contrast",
    ),
    "1.4.6": WcagCriterion(
        id="1.4.6",
        title="Contrast (Enhanced)",
        level="AAA",
        principle="Perceivable",
        summary="Enhanced contrast ratio of 7:1 for normal text (4.5:1 for large text). Reported as informational.",
        category="Contrast",
    ),
    "1.4.11": WcagCriterion(
        id="1.4.11",
        title="Non-text Contrast",
        level="AA",
        principle="Perceivable",
        summary="UI components and graphical objects require at least a 3:1 contrast ratio against adjacent colors.",
        category="Contrast",
    ),
    "2.1.1": WcagCriterion(
        id="2.1.1",
        title="Keyboard",
        level="A",
        principle="Operable",
        summary="All functionality of the content must be operable through a keyboard interface.",
        category="Keyboard & Focus",
    ),
    "2.1.2": WcagCriterion(
        id="2.1.2",
        title="No Keyboard Trap",
        level="A",
        principle="Operable",
        summary="If keyboard focus can be moved to a component, focus must be movable away using only a keyboard.",
        category="Keyboard & Focus",
    ),
    "2.4.4": WcagCriterion(
        id="2.4.4",
        title="Link Purpose (In Context)",
        level="A",
        principle="Operable",
        summary="The purpose of each link can be determined from the link text or its programmatic context.",
        category="ARIA & Semantics",
    ),
    "2.4.7": WcagCriterion(
        id="2.4.7",
        title="Focus Visible",
        level="AA",
        principle="Operable",
        summary="Any keyboard-operable user interface must have a mode of operation where the focus indicator is visible.",
        category="Keyboard & Focus",
    ),
    "2.4.11": WcagCriterion(
        id="2.4.11",
        title="Focus Not Obscured (Minimum)",
        level="AA",
        principle="Operable",
        summary="When a UI component receives keyboard focus, it should not be entirely hidden by author-created content.",
        category="Keyboard & Focus",
    ),
    "3.1.1": WcagCriterion(
        id="3.1.1",
        title="Language of Page",
        level="A",
        principle="Understandable",
        summary="The default human language of each web page can be programmatically determined.",
        category="ARIA & Semantics",
    ),
    "3.3.2": WcagCriterion(
        id="3.3.2",
        title="Labels or Instructions",
        level="A",
        principle="Understandable",
        summary="Labels or instructions are provided when content requires user input.",
        category="Forms & Labels",
    ),
    "4.1.2": WcagCriterion(
        id="4.1.2",
        title="Name, Role, Value",
        level="A",
        principle="Robust",
        summary="For all user interface components, the name and role can be programmatically determined.",
        category="Forms & Labels",
    ),
}

AXE_TAG_TO_WCAG: dict[str, str] = {
    "wcag111": "1.1.1",
    "wcag131": "1.3.1",
    "wcag143": "1.4.3",
    "wcag146": "1.4.6",
    "wcag1411": "1.4.11",
    "wcag211": "2.1.1",
    "wcag212": "2.1.2",
    "wcag244": "2.4.4",
    "wcag247": "2.4.7",
    "wcag2411": "2.4.11",
    "wcag311": "3.1.1",
    "wcag332": "3.3.2",
    "wcag412": "4.1.2",
}


def map_axe_tags_to_wcag(tags: list[str]) -> tuple[str, str]:
    """Return (criterion_id, level) for the first matching axe tag."""
    for tag in tags:
        clean = tag.lower().strip()
        if clean in AXE_TAG_TO_WCAG:
            cid = AXE_TAG_TO_WCAG[clean]
            return cid, WCAG_CRITERIA[cid].level
    return "4.1.2", "A"


def list_wcag_criteria() -> list[dict[str, Any]]:
    """Serialize all tracked WCAG 2.2 criteria for the API catalog endpoint."""
    return [
        {
            "id": c.id,
            "title": c.title,
            "level": c.level,
            "principle": c.principle,
            "summary": c.summary,
            "category": c.category,
        }
        for c in WCAG_CRITERIA.values()
    ]


def build_wcag_summary(issues: list[dict[str, Any]], outcomes: list[dict[str, Any]]) -> dict[str, Any]:
    """Aggregate pass/fail/incomplete/manual_review counts by WCAG criterion."""
    summary: dict[str, dict[str, Any]] = {}
    for cid, crit in WCAG_CRITERIA.items():
        summary[cid] = {
            "id": cid,
            "title": crit.title,
            "level": crit.level,
            "principle": crit.principle,
            "category": crit.category,
            "violations": 0,
            "passed": 0,
            "incomplete": 0,
            "manual_review": 0,
        }

    for issue in issues:
        cid = issue.get("wcag_criterion", "4.1.2")
        if cid not in summary:
            summary[cid] = {
                "id": cid,
                "title": cid,
                "level": issue.get("wcag_level", "AA"),
                "principle": "Other",
                "category": "ARIA & Semantics",
                "violations": 0,
                "passed": 0,
                "incomplete": 0,
                "manual_review": 0,
            }
        conf = issue.get("confidence", "confirmed")
        if conf == "confirmed":
            summary[cid]["violations"] += 1
        elif conf == "inconclusive":
            summary[cid]["incomplete"] += 1
        else:
            summary[cid]["manual_review"] += 1

    for outcome in outcomes:
        cid = outcome.get("wcag_criterion", "4.1.2")
        if cid in summary and outcome.get("outcome") == "pass":
            summary[cid]["passed"] += 1

    return summary
