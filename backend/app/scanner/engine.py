"""Safe Playwright Chromium orchestration for real website accessibility scans."""

from __future__ import annotations

import time
from typing import Any

from playwright.sync_api import sync_playwright

from app.core.config import get_settings
from app.core.security import is_request_url_safe, validate_scan_url
from app.scanner.alt_text_check import analyze_images
from app.scanner.axe_runner import run_axe_on_page
from app.scanner.contrast_check import analyze_contrast
from app.scanner.form_check import analyze_forms
from app.scanner.keyboard_check import analyze_keyboard
from app.scanner.scoring import compute_scores
from app.scanner.wcag_mapper import build_wcag_summary

DOM_EXTRACT_JS = r"""
() => {
  function cssSelector(el) {
    if (!el || !el.tagName) return 'unknown';
    const tag = el.tagName.toLowerCase();
    if (el.id) return `${tag}#${el.id}`;
    const cls = (typeof el.className === 'string' ? el.className : '')
      .trim().split(/\s+/).filter(Boolean).slice(0, 2);
    if (cls.length) return `${tag}.${cls.join('.')}`;
    return tag;
  }

  function resolveLabelledBy(el) {
    const ids = (el.getAttribute('aria-labelledby') || '').trim().split(/\s+/).filter(Boolean);
    return ids.map(id => {
      const target = document.getElementById(id);
      return target ? (target.innerText || target.textContent || '').trim() : '';
    }).filter(Boolean).join(' ');
  }

  function effectiveBg(el) {
    let cur = el;
    let hasBgImage = false;
    while (cur && cur.nodeType === 1) {
      const cs = window.getComputedStyle(cur);
      if (cs.backgroundImage && cs.backgroundImage !== 'none') {
        hasBgImage = true;
      }
      const bg = cs.backgroundColor;
      if (bg && bg !== 'transparent' && !bg.endsWith(', 0)') && !bg.endsWith(',0)')) {
        return { bg, hasBgImage };
      }
      cur = cur.parentElement;
    }
    return { bg: 'rgb(255, 255, 255)', hasBgImage };
  }

  // 1. Images
  const images = Array.from(document.querySelectorAll('img')).slice(0, 120).map(img => {
    const interactive = img.closest('a, button, [role="link"], [role="button"]');
    const parentName = interactive ? (
      (interactive.innerText || interactive.textContent || '').trim() ||
      (interactive.getAttribute('aria-label') || '').trim() ||
      resolveLabelledBy(interactive)
    ) : '';
    return {
      selector: cssSelector(img),
      src: img.getAttribute('src') || '',
      has_alt: img.hasAttribute('alt'),
      alt: img.getAttribute('alt'),
      role: img.getAttribute('role') || '',
      aria_hidden: img.getAttribute('aria-hidden') === 'true',
      aria_label: img.getAttribute('aria-label') || '',
      aria_labelledby_text: resolveLabelledBy(img),
      in_link_or_button: Boolean(interactive),
      parent_accessible_name: parentName,
      outer_html: (img.outerHTML || '').slice(0, 320),
    };
  });

  // 2. Text contrast samples
  const textCandidates = Array.from(document.querySelectorAll(
    'p, h1, h2, h3, h4, h5, h6, a, button, label, li, td, th, span, small'
  )).filter(el => {
    const rect = el.getBoundingClientRect();
    if (rect.width === 0 || rect.height === 0) return false;
    const cs = window.getComputedStyle(el);
    if (cs.visibility === 'hidden' || cs.display === 'none' || parseFloat(cs.opacity) === 0) return false;
    const directText = Array.from(el.childNodes)
      .filter(n => n.nodeType === 3)
      .map(n => n.textContent || '')
      .join(' ').trim();
    return directText.length >= 2;
  }).slice(0, 100);

  const contrast_samples = textCandidates.map(el => {
    const cs = window.getComputedStyle(el);
    const { bg, hasBgImage } = effectiveBg(el);
    const directText = Array.from(el.childNodes)
      .filter(n => n.nodeType === 3)
      .map(n => n.textContent || '')
      .join(' ').trim().slice(0, 120);
    return {
      selector: cssSelector(el),
      text: directText,
      color: cs.color,
      background_color: bg,
      has_background_image: hasBgImage,
      font_size_px: parseFloat(cs.fontSize) || 16,
      font_weight: parseInt(cs.fontWeight, 10) || 400,
    };
  });

  // 3. Form controls & buttons
  const controls = Array.from(document.querySelectorAll('input, textarea, select, button')).slice(0, 120).map(el => {
    const tag = el.tagName.toLowerCase();
    const id = el.id || '';
    const labelFor = id ? document.querySelector(`label[for="${CSS.escape(id)}"]`) : null;
    const wrapLabel = el.closest('label');
    const innerImg = el.querySelector('img[alt]');
    return {
      selector: cssSelector(el),
      tag,
      type: el.getAttribute('type') || '',
      id,
      label_for_text: labelFor ? (labelFor.innerText || labelFor.textContent || '').trim() : '',
      wrapping_label_text: wrapLabel ? (wrapLabel.innerText || wrapLabel.textContent || '').trim() : '',
      aria_label: el.getAttribute('aria-label') || '',
      aria_labelledby_text: resolveLabelledBy(el),
      title: el.getAttribute('title') || '',
      placeholder: el.getAttribute('placeholder') || '',
      text_content: (el.innerText || el.textContent || '').trim(),
      value: el.getAttribute('value') || '',
      image_alt: innerImg ? (innerImg.getAttribute('alt') || '').trim() : '',
      outer_html: (el.outerHTML || '').slice(0, 320),
    };
  });

  // 4. Static keyboard risks
  const positive_tabindex = Array.from(document.querySelectorAll('[tabindex]'))
    .filter(el => parseInt(el.getAttribute('tabindex') || '0', 10) > 0)
    .slice(0, 20)
    .map(cssSelector);

  const clickable_non_interactive = Array.from(document.querySelectorAll('div, span'))
    .filter(el => {
      if (el.getAttribute('role') || el.hasAttribute('tabindex')) return false;
      const hasClick = el.hasAttribute('onclick');
      return hasClick;
    })
    .slice(0, 20)
    .map(el => ({
      selector: cssSelector(el),
      tag: el.tagName.toLowerCase(),
      outer_html: (el.outerHTML || '').slice(0, 280),
    }));

  return { images, contrast_samples, controls, positive_tabindex, clickable_non_interactive };
}
"""

ACTIVE_FOCUS_JS = r"""
() => {
  const el = document.activeElement;
  if (!el || el === document.body || el === document.documentElement) {
    return null;
  }
  const cs = window.getComputedStyle(el);
  const tag = el.tagName.toLowerCase();
  const id = el.id ? `#${el.id}` : '';
  const cls = (typeof el.className === 'string' ? el.className : '')
    .trim().split(/\s+/).filter(Boolean).slice(0, 1).map(c => `.${c}`).join('');
  const outlineStyle = cs.outlineStyle || 'none';
  const outlineWidth = parseFloat(cs.outlineWidth || '0') || 0;
  const boxShadow = cs.boxShadow || 'none';
  const hasVisibleFocus = (outlineStyle !== 'none' && outlineWidth > 0) || boxShadow !== 'none';
  return {
    selector: `${tag}${id}${cls}`,
    outline: `${outlineWidth}px ${outlineStyle}`,
    box_shadow: boxShadow,
    has_visible_focus: hasVisibleFocus,
  };
}
"""


def run_accessibility_scan(
    url: str,
    *,
    check_keyboard: bool = True,
    timeout_seconds: int | None = None,
) -> dict[str, Any]:
    """Execute a full end-to-end accessibility scan against a target URL."""
    settings = get_settings()
    allow_loopback = settings.allow_loopback_for_tests
    timeout_ms = (timeout_seconds or settings.scan_timeout_seconds) * 1000
    max_tabs = settings.max_keyboard_tabs

    safe_url = validate_scan_url(url, allow_loopback=allow_loopback, resolve_dns=True)
    started = time.perf_counter()

    with sync_playwright() as p:
        browser = p.chromium.launch(
            headless=True,
            args=["--disable-dev-shm-usage", "--no-sandbox"],
        )
        context = browser.new_context(
            viewport={"width": 1280, "height": 800},
            accept_downloads=False,
            ignore_https_errors=False,
        )
        page = context.new_page()
        page.set_default_timeout(timeout_ms)

        def handle_route(route: Any) -> None:
            req_url = route.request.url
            if not is_request_url_safe(req_url, allow_loopback=allow_loopback):
                route.abort()
                return
            route.continue_()

        page.route("**/*", handle_route)

        try:
            page.goto(safe_url, wait_until="domcontentloaded", timeout=timeout_ms)
            try:
                page.wait_for_load_state("networkidle", timeout=min(6000, timeout_ms))
            except Exception:
                pass

            final_url = page.url
            # Re-verify final redirected destination
            validate_scan_url(final_url, allow_loopback=allow_loopback, resolve_dns=True)
            page_title = (page.title() or "").strip()[:512]

            extracted = page.evaluate(DOM_EXTRACT_JS)

            axe_issues, axe_outcomes = run_axe_on_page(page)
            img_issues, img_outcomes = analyze_images(extracted.get("images", []))
            contrast_issues, contrast_outcomes = analyze_contrast(extracted.get("contrast_samples", []))
            form_issues, form_outcomes = analyze_forms(extracted.get("controls", []))

            keyboard_data: dict[str, Any] = {
                "visited": [],
                "trap_selector": None,
                "positive_tabindex": extracted.get("positive_tabindex", []),
                "clickable_non_interactive": extracted.get("clickable_non_interactive", []),
            }

            if check_keyboard:
                visited: list[dict[str, Any]] = []
                repeat_count = 0
                prev_sel: str | None = None
                trap_sel: str | None = None

                for _ in range(min(max_tabs, 35)):
                    page.keyboard.press("Tab")
                    info = page.evaluate(ACTIVE_FOCUS_JS)
                    if info is None:
                        prev_sel = None
                        repeat_count = 0
                        continue
                    visited.append(info)
                    cur_sel = info.get("selector")
                    if cur_sel == prev_sel:
                        repeat_count += 1
                        if repeat_count >= 3:
                            # Confirm whether Shift+Tab can escape
                            page.keyboard.press("Shift+Tab")
                            back = page.evaluate(ACTIVE_FOCUS_JS)
                            if back and back.get("selector") == cur_sel:
                                trap_sel = cur_sel
                                break
                            repeat_count = 0
                    else:
                        repeat_count = 0
                    prev_sel = cur_sel

                keyboard_data["visited"] = visited
                keyboard_data["trap_selector"] = trap_sel

            kb_issues, kb_outcomes = analyze_keyboard(keyboard_data)
        finally:
            context.close()
            browser.close()

    all_issues = img_issues + contrast_issues + form_issues + kb_issues + axe_issues
    all_outcomes = img_outcomes + contrast_outcomes + form_outcomes + kb_outcomes + axe_outcomes

    overall_score, breakdown = compute_scores(all_issues, all_outcomes)
    wcag_summary = build_wcag_summary(all_issues, all_outcomes)
    duration_ms = round((time.perf_counter() - started) * 1000)

    confirmed = [i for i in all_issues if i.get("confidence") == "confirmed"]
    incomplete_count = sum(1 for o in all_outcomes if o.get("outcome") == "incomplete")
    manual_review_count = sum(1 for i in all_issues if i.get("confidence") == "manual_review")
    passed_count = sum(1 for o in all_outcomes if o.get("outcome") == "pass")

    return {
        "requested_url": safe_url,
        "final_url": final_url,
        "page_title": page_title or safe_url,
        "score_overall": overall_score,
        "score_breakdown": breakdown,
        "wcag_summary": wcag_summary,
        "total_violations": len(confirmed),
        "critical_count": sum(1 for i in confirmed if i.get("severity") == "critical"),
        "serious_count": sum(1 for i in confirmed if i.get("severity") == "serious"),
        "moderate_count": sum(1 for i in confirmed if i.get("severity") == "moderate"),
        "minor_count": sum(1 for i in confirmed if i.get("severity") == "minor"),
        "passed_count": passed_count,
        "incomplete_count": incomplete_count,
        "manual_review_count": manual_review_count,
        "duration_ms": duration_ms,
        "issues": all_issues,
        "check_outcomes": all_outcomes,
    }
