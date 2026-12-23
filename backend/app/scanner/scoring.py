"""Transparent 0-100 accessibility scoring engine (non-certification)."""

from __future__ import annotations

from typing import Any

CATEGORY_WEIGHTS: dict[str, float] = {
    "Alt Text": 0.25,
    "Contrast": 0.25,
    "Forms & Labels": 0.25,
    "Keyboard & Focus": 0.15,
    "ARIA & Semantics": 0.10,
}

SEVERITY_PENALTY: dict[str, float] = {
    "critical": 18.0,
    "serious": 10.0,
    "moderate": 5.0,
    "minor": 2.0,
}

SOURCE_TO_CATEGORY: dict[str, str] = {
    "alt_text": "Alt Text",
    "contrast": "Contrast",
    "form": "Forms & Labels",
    "keyboard": "Keyboard & Focus",
    "axe": "ARIA & Semantics",
}


def compute_scores(
    issues: list[dict[str, Any]],
    outcomes: list[dict[str, Any]],
) -> tuple[int | None, list[dict[str, Any]]]:
    """Compute category scores and weighted overall 0-100 score.

    Only applicable automated pass/fail checks contribute. Incomplete and
    manual_review items are never counted as passes.
    """
    cat_stats: dict[str, dict[str, Any]] = {
        cat: {
            "category": cat,
            "passed": 0,
            "failed": 0,
            "incomplete": 0,
            "manual_review": 0,
            "penalty": 0.0,
            "weight": weight,
        }
        for cat, weight in CATEGORY_WEIGHTS.items()
    }

    for outcome in outcomes:
        cat = outcome.get("category") or "ARIA & Semantics"
        if cat not in cat_stats:
            cat = "ARIA & Semantics"
        state = outcome.get("outcome")
        if state == "pass":
            cat_stats[cat]["passed"] += 1
        elif state == "fail":
            cat_stats[cat]["failed"] += 1
        elif state == "incomplete":
            cat_stats[cat]["incomplete"] += 1
        elif state == "manual_review":
            cat_stats[cat]["manual_review"] += 1

    for issue in issues:
        if issue.get("confidence") != "confirmed":
            continue
        source = issue.get("source") or "axe"
        cat = SOURCE_TO_CATEGORY.get(source, "ARIA & Semantics")
        sev = (issue.get("severity") or "moderate").lower()
        cat_stats[cat]["penalty"] += SEVERITY_PENALTY.get(sev, 5.0)

    breakdown: list[dict[str, Any]] = []
    weighted_sum = 0.0
    active_weight = 0.0

    for cat, stats in cat_stats.items():
        applicable = stats["passed"] + stats["failed"]
        if applicable == 0 and stats["penalty"] == 0:
            score: int | None = None
        else:
            pass_rate = (stats["passed"] / applicable) * 100.0 if applicable > 0 else 100.0
            # Blend pass rate with bounded severity deduction so critical errors bite clearly.
            deduction = min(65.0, stats["penalty"] * 0.6)
            raw = max(0.0, min(100.0, (pass_rate * 0.65) + (max(0.0, 100.0 - deduction) * 0.35)))
            score = round(raw)
            weighted_sum += score * stats["weight"]
            active_weight += stats["weight"]

        breakdown.append(
            {
                "category": cat,
                "score": score,
                "passed": stats["passed"],
                "failed": stats["failed"],
                "incomplete": stats["incomplete"],
                "manual_review": stats["manual_review"],
                "weight": stats["weight"],
            }
        )

    overall = round(weighted_sum / active_weight) if active_weight > 0 else None
    return overall, breakdown
