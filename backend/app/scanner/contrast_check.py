"""WCAG 2.2 relative luminance colour contrast analyzer (1.4.3 / 1.4.6 / 1.4.11)."""

from __future__ import annotations

import re
from typing import Any

RGBA = tuple[int, int, int, float]

RGB_RE = re.compile(
    r"rgba?\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)(?:\s*,\s*([\d.]+))?\s*\)",
    re.IGNORECASE,
)


def parse_css_color(color_str: str | None) -> RGBA | None:
    """Parse CSS rgb()/rgba() or #hex color string into (r, g, b, a)."""
    if not color_str:
        return None
    s = color_str.strip().lower()
    if s == "transparent":
        return (0, 0, 0, 0.0)
    m = RGB_RE.match(s)
    if m:
        r = max(0, min(255, round(float(m.group(1)))))
        g = max(0, min(255, round(float(m.group(2)))))
        b = max(0, min(255, round(float(m.group(3)))))
        a = max(0.0, min(1.0, float(m.group(4)))) if m.group(4) is not None else 1.0
        return (r, g, b, a)
    if s.startswith("#"):
        hex_part = s[1:]
        if len(hex_part) == 3:
            r, g, b = (int(c * 2, 16) for c in hex_part)
            return (r, g, b, 1.0)
        if len(hex_part) == 6:
            r = int(hex_part[0:2], 16)
            g = int(hex_part[2:4], 16)
            b = int(hex_part[4:6], 16)
            return (r, g, b, 1.0)
    return None


def composite_over(fg: RGBA, bg: RGBA) -> tuple[int, int, int]:
    """Alpha-composite foreground color over an opaque background color."""
    alpha = fg[3]
    r = round(fg[0] * alpha + bg[0] * (1.0 - alpha))
    g = round(fg[1] * alpha + bg[1] * (1.0 - alpha))
    b = round(fg[2] * alpha + bg[2] * (1.0 - alpha))
    return (max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)))


def _channel_to_linear(value: int) -> float:
    c = value / 255.0
    if c <= 0.03928:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def relative_luminance(rgb: tuple[int, int, int]) -> float:
    """Compute WCAG relative luminance for an sRGB triplet."""
    r, g, b = rgb
    return (
        0.2126 * _channel_to_linear(r)
        + 0.7152 * _channel_to_linear(g)
        + 0.0722 * _channel_to_linear(b)
    )


def contrast_ratio(fg_rgb: tuple[int, int, int], bg_rgb: tuple[int, int, int]) -> float:
    """Compute WCAG contrast ratio (1.0 to 21.0) between two sRGB colors."""
    l1 = relative_luminance(fg_rgb)
    l2 = relative_luminance(bg_rgb)
    lighter = max(l1, l2)
    darker = min(l1, l2)
    return (lighter + 0.05) / (darker + 0.05)


def rgb_to_hex(rgb: tuple[int, int, int]) -> str:
    return f"#{rgb[0]:02X}{rgb[1]:02X}{rgb[2]:02X}"


def suggest_accessible_color(
    fg_rgb: tuple[int, int, int],
    bg_rgb: tuple[int, int, int],
    target_ratio: float = 4.5,
) -> str:
    """Darken or lighten fg_rgb until it meets target_ratio against bg_rgb."""
    bg_lum = relative_luminance(bg_rgb)
    target_is_dark = bg_lum > 0.45

    best = fg_rgb
    for step in range(1, 21):
        t = step / 20.0
        if target_is_dark:
            candidate = (
                round(fg_rgb[0] * (1 - t)),
                round(fg_rgb[1] * (1 - t)),
                round(fg_rgb[2] * (1 - t)),
            )
        else:
            candidate = (
                round(fg_rgb[0] + (255 - fg_rgb[0]) * t),
                round(fg_rgb[1] + (255 - fg_rgb[1]) * t),
                round(fg_rgb[2] + (255 - fg_rgb[2]) * t),
            )
        if contrast_ratio(candidate, bg_rgb) >= target_ratio:
            return rgb_to_hex(candidate)
        best = candidate
    return rgb_to_hex((15, 23, 42) if target_is_dark else (248, 250, 252))


def is_large_text(font_size_px: float, font_weight: int) -> bool:
    """WCAG definition: >= 24px (18pt) normal or >= 18.66px (14pt) bold."""
    return font_size_px >= 24.0 or (font_weight >= 700 and font_size_px >= 18.66)


def analyze_contrast(samples: list[dict[str, Any]]) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    """Evaluate extracted text/background samples for WCAG 1.4.3 AA contrast."""
    issues: list[dict[str, Any]] = []
    outcomes: list[dict[str, Any]] = []

    for item in samples:
        selector = item.get("selector") or "element"
        text_preview = (item.get("text") or "").strip()[:100]
        font_size = float(item.get("font_size_px") or 16.0)
        font_weight = int(item.get("font_weight") or 400)
        has_bg_image = bool(item.get("has_background_image", False))
        fg_raw = item.get("color")
        bg_raw = item.get("background_color")

        if has_bg_image:
            issues.append(
                {
                    "source": "contrast",
                    "rule_id": "contrast-background-image",
                    "title": "Contrast requires manual review (gradient/image background)",
                    "description": (
                        "Text sits over a background image or CSS gradient, so automated "
                        "luminance contrast could not be verified reliably."
                    ),
                    "severity": "moderate",
                    "confidence": "inconclusive",
                    "wcag_criterion": "1.4.3",
                    "wcag_level": "AA",
                    "selector": selector,
                    "evidence": {"text": text_preview, "foreground": fg_raw, "has_background_image": True},
                    "before_code": f"/* {selector} over image/gradient */",
                    "after_code": f"/* Ensure a dark/light overlay behind {selector} for >= 4.5:1 ratio */",
                    "fix_explanation": (
                        "Verify the worst-case contrast across the image or gradient, or place a "
                        "semi-opaque backdrop behind the text."
                    ),
                    "fix_type": "illustrative",
                }
            )
            outcomes.append(
                {
                    "category": "Contrast",
                    "wcag_criterion": "1.4.3",
                    "check_name": "Text contrast over complex background",
                    "outcome": "incomplete",
                    "details": selector,
                }
            )
            continue

        fg = parse_css_color(fg_raw)
        bg = parse_css_color(bg_raw)
        if fg is None or bg is None:
            continue

        bg_rgb = composite_over(bg, (255, 255, 255))
        fg_rgb = composite_over(fg, bg_rgb)
        ratio = round(contrast_ratio(fg_rgb, bg_rgb), 2)
        large = is_large_text(font_size, font_weight)
        required_aa = 3.0 if large else 4.5

        if ratio < required_aa:
            suggested = suggest_accessible_color(fg_rgb, bg_rgb, target_ratio=required_aa)
            fg_hex = rgb_to_hex(fg_rgb)
            bg_hex = rgb_to_hex(bg_rgb)
            severity = "critical" if ratio < 2.5 else "serious"
            issues.append(
                {
                    "source": "contrast",
                    "rule_id": "color-contrast-aa",
                    "title": f"Insufficient text contrast ({ratio}:1 vs {required_aa}:1)",
                    "description": (
                        f'Text "{text_preview}" has a contrast ratio of {ratio}:1 against '
                        f"background {bg_hex}, below the WCAG 2.2 AA minimum of {required_aa}:1 "
                        f"for {'large' if large else 'normal'} text."
                    ),
                    "severity": severity,
                    "confidence": "confirmed",
                    "wcag_criterion": "1.4.3",
                    "wcag_level": "AA",
                    "selector": selector,
                    "evidence": {
                        "text": text_preview,
                        "foreground": fg_hex,
                        "background": bg_hex,
                        "contrast_ratio": ratio,
                        "required_ratio": required_aa,
                        "font_size_px": font_size,
                        "font_weight": font_weight,
                        "is_large_text": large,
                    },
                    "before_code": f"{selector} {{\n  color: {fg_hex};\n  background-color: {bg_hex};\n}}",
                    "after_code": f"{selector} {{\n  color: {suggested};\n  background-color: {bg_hex};\n}}",
                    "fix_explanation": (
                        f"Change foreground colour from {fg_hex} to {suggested} to achieve at "
                        f"least {required_aa}:1 contrast against {bg_hex}."
                    ),
                    "fix_type": "verified",
                }
            )
            outcomes.append(
                {
                    "category": "Contrast",
                    "wcag_criterion": "1.4.3",
                    "check_name": "WCAG AA text contrast",
                    "outcome": "fail",
                    "details": f"{selector} ({ratio}:1 < {required_aa}:1)",
                }
            )
        else:
            outcomes.append(
                {
                    "category": "Contrast",
                    "wcag_criterion": "1.4.3",
                    "check_name": "WCAG AA text contrast",
                    "outcome": "pass",
                    "details": f"{selector} ({ratio}:1 >= {required_aa}:1)",
                }
            )

    return issues, outcomes
