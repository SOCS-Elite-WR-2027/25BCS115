"""Custom analyzer for missing and low-quality image alternative text (WCAG 1.1.1)."""

from __future__ import annotations

import re
from typing import Any

PLACEHOLDER_ALTS = frozenset(
    {
        "image",
        "img",
        "photo",
        "picture",
        "pic",
        "graphic",
        "banner",
        "logo",
        "icon",
        "spacer",
        "untitled",
        "placeholder",
        "thumbnail",
        "avatar",
        "alt",
    }
)

FILENAME_PATTERN = re.compile(
    r"^(?:img|dsc|screenshot|image|photo|pic|frame)?[-_ ]?\d{0,8}\.(?:png|jpe?g|gif|webp|svg|bmp|avif)$",
    re.IGNORECASE,
)


def analyze_images(images: list[dict[str, Any]]) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    """Evaluate extracted <img> elements for WCAG 1.1.1 compliance.

    Returns (issues, check_outcomes).
    """
    issues: list[dict[str, Any]] = []
    outcomes: list[dict[str, Any]] = []

    for img in images:
        selector = img.get("selector") or "img"
        src = (img.get("src") or "").strip()
        has_alt = bool(img.get("has_alt", False))
        alt = img.get("alt")
        alt_text = "" if alt is None else str(alt).strip()
        role = (img.get("role") or "").strip().lower()
        aria_hidden = bool(img.get("aria_hidden", False))
        aria_label = (img.get("aria_label") or "").strip()
        aria_labelledby_text = (img.get("aria_labelledby_text") or "").strip()
        in_link_or_button = bool(img.get("in_link_or_button", False))
        parent_accessible_name = (img.get("parent_accessible_name") or "").strip()
        snippet = (img.get("outer_html") or f'<img src="{src}">')[:320]

        # Skip genuinely aria-hidden non-interactive images
        if aria_hidden and not in_link_or_button:
            outcomes.append(
                {
                    "category": "Alt Text",
                    "wcag_criterion": "1.1.1",
                    "check_name": "Decorative image hidden from assistive tech",
                    "outcome": "not_applicable",
                    "details": selector,
                }
            )
            continue

        # Linked image without any accessible name on image or parent control
        if in_link_or_button and not alt_text and not aria_label and not aria_labelledby_text and not parent_accessible_name:
            after = snippet.replace(
                ">", ' alt="Describe destination action">', 1
            ) if not has_alt else re.sub(r'alt\s*=\s*["\'][^"\']*["\']', 'alt="Describe destination action"', snippet, count=1)
            issues.append(
                {
                    "source": "alt_text",
                    "rule_id": "linked-image-empty-alt",
                    "title": "Linked image missing accessible name",
                    "description": (
                        "An image inside a link or button has no alternative text and no "
                        "parent accessible name, so screen readers cannot announce its purpose."
                    ),
                    "severity": "critical",
                    "confidence": "confirmed",
                    "wcag_criterion": "1.1.1",
                    "wcag_level": "A",
                    "selector": selector,
                    "evidence": {"src": src[:200], "in_interactive_parent": True},
                    "before_code": snippet,
                    "after_code": after,
                    "fix_explanation": (
                        "Add concise alt text describing the link destination or button action, "
                        "or provide visible text / aria-label on the parent element."
                    ),
                    "fix_type": "illustrative",
                }
            )
            outcomes.append(
                {
                    "category": "Alt Text",
                    "wcag_criterion": "1.1.1",
                    "check_name": "Linked image alternative text",
                    "outcome": "fail",
                    "details": selector,
                }
            )
            continue

        # Missing alt attribute entirely (without aria-label/labelledby)
        if not has_alt and not aria_label and not aria_labelledby_text and role not in {"presentation", "none"}:
            after = (
                re.sub(r"/?>\s*$", ' alt="Describe the image content">', snippet)
                if "<img" in snippet.lower()
                else f'<img src="{src}" alt="Describe the image content">'
            )
            issues.append(
                {
                    "source": "alt_text",
                    "rule_id": "img-missing-alt",
                    "title": "Image missing alt attribute",
                    "description": (
                        "This <img> element does not have an alt attribute. Screen readers "
                        "may read the raw image filename instead."
                    ),
                    "severity": "critical",
                    "confidence": "confirmed",
                    "wcag_criterion": "1.1.1",
                    "wcag_level": "A",
                    "selector": selector,
                    "evidence": {"src": src[:200], "has_alt": False},
                    "before_code": snippet,
                    "after_code": after,
                    "fix_explanation": (
                        "Add a descriptive alt attribute for informative images, or use alt=\"\" "
                        "if the image is purely decorative."
                    ),
                    "fix_type": "illustrative",
                }
            )
            outcomes.append(
                {
                    "category": "Alt Text",
                    "wcag_criterion": "1.1.1",
                    "check_name": "Image alt attribute present",
                    "outcome": "fail",
                    "details": selector,
                }
            )
            continue

        # Valid decorative empty alt=""
        if has_alt and alt_text == "":
            outcomes.append(
                {
                    "category": "Alt Text",
                    "wcag_criterion": "1.1.1",
                    "check_name": "Decorative image marked with empty alt",
                    "outcome": "pass",
                    "details": selector,
                }
            )
            continue

        effective_alt = alt_text or aria_label or aria_labelledby_text
        if effective_alt:
            normalized = effective_alt.lower().strip()
            if normalized in PLACEHOLDER_ALTS or FILENAME_PATTERN.match(normalized):
                after = re.sub(
                    r'alt\s*=\s*["\'][^"\']*["\']',
                    'alt="Meaningful description of what the image shows"',
                    snippet,
                    count=1,
                )
                issues.append(
                    {
                        "source": "alt_text",
                        "rule_id": "img-suspicious-alt",
                        "title": "Suspicious placeholder or filename alt text",
                        "description": (
                            f'The alt text "{effective_alt}" appears to be a generic placeholder '
                            "or raw filename rather than a meaningful description."
                        ),
                        "severity": "moderate",
                        "confidence": "manual_review",
                        "wcag_criterion": "1.1.1",
                        "wcag_level": "A",
                        "selector": selector,
                        "evidence": {"src": src[:200], "alt": effective_alt},
                        "before_code": snippet,
                        "after_code": after,
                        "fix_explanation": (
                            "Replace placeholder or filename text with a concise description "
                            "of the image's meaning in context."
                        ),
                        "fix_type": "illustrative",
                    }
                )
                outcomes.append(
                    {
                        "category": "Alt Text",
                        "wcag_criterion": "1.1.1",
                        "check_name": "Image alt text quality",
                        "outcome": "manual_review",
                        "details": f'{selector} (alt="{effective_alt}")',
                    }
                )
                continue

        outcomes.append(
            {
                "category": "Alt Text",
                "wcag_criterion": "1.1.1",
                "check_name": "Image has non-empty alternative text",
                "outcome": "pass",
                "details": selector,
            }
        )

    return issues, outcomes
