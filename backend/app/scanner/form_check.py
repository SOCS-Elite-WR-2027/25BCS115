"""Custom analyzer for form control accessible names and labels (WCAG 3.3.2 / 4.1.2)."""

from __future__ import annotations

from typing import Any

EXEMPT_INPUT_TYPES = frozenset({"hidden"})


def analyze_forms(controls: list[dict[str, Any]]) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    """Check form fields and buttons for programmatic accessible names."""
    issues: list[dict[str, Any]] = []
    outcomes: list[dict[str, Any]] = []

    for ctrl in controls:
        tag = (ctrl.get("tag") or "input").lower()
        input_type = (ctrl.get("type") or "").lower()
        if tag == "input" and input_type in EXEMPT_INPUT_TYPES:
            continue

        selector = ctrl.get("selector") or tag
        ctrl_id = (ctrl.get("id") or "").strip()
        label_for_text = (ctrl.get("label_for_text") or "").strip()
        wrapping_label_text = (ctrl.get("wrapping_label_text") or "").strip()
        aria_label = (ctrl.get("aria_label") or "").strip()
        aria_labelledby_text = (ctrl.get("aria_labelledby_text") or "").strip()
        title = (ctrl.get("title") or "").strip()
        placeholder = (ctrl.get("placeholder") or "").strip()
        text_content = (ctrl.get("text_content") or "").strip()
        value = (ctrl.get("value") or "").strip()
        snippet = (ctrl.get("outer_html") or f"<{tag}>")[:320]

        is_button_like = tag == "button" or (
            tag == "input" and input_type in {"submit", "button", "reset", "image"}
        )

        if is_button_like:
            has_name = bool(text_content or aria_label or aria_labelledby_text or title or value or ctrl.get("image_alt"))
            if not has_name:
                after = (
                    snippet.replace("><", ">Submit<", 1)
                    if "><" in snippet
                    else f'<button type="button" aria-label="Descriptive action">{text_content}</button>'
                )
                issues.append(
                    {
                        "source": "form",
                        "rule_id": "button-name-missing",
                        "title": "Button missing accessible name",
                        "description": (
                            "This button has no visible text, aria-label, or accessible title, "
                            "leaving assistive technology users unsure of its action."
                        ),
                        "severity": "critical",
                        "confidence": "confirmed",
                        "wcag_criterion": "4.1.2",
                        "wcag_level": "A",
                        "selector": selector,
                        "evidence": {"tag": tag, "type": input_type},
                        "before_code": snippet,
                        "after_code": after,
                        "fix_explanation": "Add concise button text or an aria-label describing the action.",
                        "fix_type": "illustrative",
                    }
                )
                outcomes.append(
                    {
                        "category": "Forms & Labels",
                        "wcag_criterion": "4.1.2",
                        "check_name": "Button accessible name",
                        "outcome": "fail",
                        "details": selector,
                    }
                )
            else:
                outcomes.append(
                    {
                        "category": "Forms & Labels",
                        "wcag_criterion": "4.1.2",
                        "check_name": "Button accessible name",
                        "outcome": "pass",
                        "details": selector,
                    }
                )
            continue

        # Standard input/textarea/select controls
        has_label = bool(label_for_text or wrapping_label_text or aria_label or aria_labelledby_text)
        if not has_label:
            suggested_id = ctrl_id or "field-id"
            label_hint = placeholder or "Field Label"
            after = (
                f'<label for="{suggested_id}">{label_hint}</label>\n{snippet}'
                if ctrl_id
                else f'<label for="{suggested_id}">{label_hint}</label>\n<{tag} id="{suggested_id}" type="{input_type or "text"}">'
            )
            severity = "serious" if (placeholder or title) else "critical"
            desc = (
                f'This <{tag}> relies only on placeholder/title ("{placeholder or title}") '
                "without an associated <label> or ARIA label."
                if (placeholder or title)
                else f"This <{tag}> form control has no associated <label>, aria-label, or aria-labelledby."
            )
            issues.append(
                {
                    "source": "form",
                    "rule_id": "form-control-unlabelled",
                    "title": f"Unlabelled form control (<{tag}>)",
                    "description": desc,
                    "severity": severity,
                    "confidence": "confirmed",
                    "wcag_criterion": "3.3.2",
                    "wcag_level": "A",
                    "selector": selector,
                    "evidence": {
                        "tag": tag,
                        "type": input_type,
                        "placeholder": placeholder,
                        "title": title,
                    },
                    "before_code": snippet,
                    "after_code": after,
                    "fix_explanation": (
                        "Associate a visible <label for=\"...\"> element with the input's id, "
                        "or provide aria-label / aria-labelledby when a visible label is not appropriate."
                    ),
                    "fix_type": "illustrative",
                }
            )
            outcomes.append(
                {
                    "category": "Forms & Labels",
                    "wcag_criterion": "3.3.2",
                    "check_name": "Form control has programmatic label",
                    "outcome": "fail",
                    "details": selector,
                }
            )
        else:
            outcomes.append(
                {
                    "category": "Forms & Labels",
                    "wcag_criterion": "3.3.2",
                    "check_name": "Form control has programmatic label",
                    "outcome": "pass",
                    "details": selector,
                }
            )

    return issues, outcomes
