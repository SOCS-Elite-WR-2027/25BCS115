"""Pydantic v2 request and response DTOs for AccessAudit."""

from __future__ import annotations

from datetime import datetime
from typing import Any

from pydantic import BaseModel, ConfigDict, Field


class ScanCreateRequest(BaseModel):
    """Request body for triggering a new accessibility scan."""

    url: str = Field(..., min_length=3, max_length=2048, description="Target HTTP/HTTPS URL")
    check_keyboard: bool = Field(
        default=True, description="Run bounded Tab/Shift+Tab keyboard checks"
    )
    timeout_seconds: int | None = Field(
        default=None, ge=5, le=120, description="Optional scan timeout override"
    )


class CategoryScoreDTO(BaseModel):
    """Score breakdown for a single accessibility category."""

    category: str
    score: int | None
    passed: int
    failed: int
    incomplete: int
    manual_review: int
    weight: float


class IssueDTO(BaseModel):
    """Serialized accessibility finding."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    source: str
    rule_id: str
    title: str
    description: str
    severity: str
    confidence: str
    wcag_criterion: str
    wcag_level: str
    selector: str | None = None
    evidence: dict[str, Any] = Field(default_factory=dict)
    before_code: str | None = None
    after_code: str | None = None
    fix_explanation: str | None = None
    fix_type: str = "illustrative"


class CheckOutcomeDTO(BaseModel):
    """Outcome of a single automated or heuristic check."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    category: str
    wcag_criterion: str
    check_name: str
    outcome: str
    details: str | None = None


class ScanSummaryDTO(BaseModel):
    """Compact scan summary for list/history endpoints."""

    id: str
    requested_url: str
    final_url: str | None = None
    page_title: str | None = None
    status: str
    error_message: str | None = None
    score_overall: int | None = None
    total_violations: int = 0
    critical_count: int = 0
    serious_count: int = 0
    moderate_count: int = 0
    minor_count: int = 0
    passed_count: int = 0
    incomplete_count: int = 0
    manual_review_count: int = 0
    duration_ms: int | None = None
    created_at: datetime
    completed_at: datetime | None = None


class ScanDetailDTO(ScanSummaryDTO):
    """Full scan result including issues, category scores, and outcomes."""

    disclaimer: str = (
        "AccessAudit provides an automated and heuristic WCAG 2.2 AA assessment "
        "with manual-review guidance. It is not an official WCAG conformance certification."
    )
    score_breakdown: list[CategoryScoreDTO] = Field(default_factory=list)
    wcag_summary: dict[str, Any] = Field(default_factory=dict)
    issues: list[IssueDTO] = Field(default_factory=list)
    check_outcomes: list[CheckOutcomeDTO] = Field(default_factory=list)


class ScanListResponse(BaseModel):
    """Paginated scan history payload."""

    items: list[ScanSummaryDTO]
    total: int
    limit: int
    offset: int


class WcagCriterionDTO(BaseModel):
    """Reference entry for a WCAG 2.2 criterion."""

    id: str
    title: str
    level: str
    principle: str
    summary: str
    category: str
