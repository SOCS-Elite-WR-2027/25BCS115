"""Structured JSON report generator for stored accessibility scans."""

from __future__ import annotations

import json
from typing import Any

from app.schemas.scan import ScanDetailDTO


def build_json_report(scan: ScanDetailDTO) -> bytes:
    """Serialize a ScanDetailDTO into a formatted, UTF-8 JSON document."""
    payload: dict[str, Any] = {
        "report_type": "AccessAudit Accessibility Report",
        "standard": "WCAG 2.2 Level AA (Automated + Heuristic Assessment)",
        "disclaimer": scan.disclaimer,
        "scan": scan.model_dump(mode="json"),
    }
    return json.dumps(payload, indent=2, ensure_ascii=False).encode("utf-8")
