"""Scan CRUD, execution, issue filtering, and WCAG catalog endpoints."""

from __future__ import annotations

from datetime import datetime, timezone
import json

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import asc, desc, func, or_, select
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.security import UrlValidationError, validate_scan_url
from app.db.database import get_db
from app.db.models import CheckOutcome, Issue, Scan
from app.scanner.engine import run_accessibility_scan
from app.scanner.wcag_mapper import list_wcag_criteria
from app.schemas.scan import (
    CategoryScoreDTO,
    CheckOutcomeDTO,
    IssueDTO,
    ScanCreateRequest,
    ScanDetailDTO,
    ScanListResponse,
    ScanSummaryDTO,
    WcagCriterionDTO,
)

router = APIRouter(prefix="/api/v1", tags=["scans"])


def _to_summary(scan: Scan) -> ScanSummaryDTO:
    return ScanSummaryDTO(
        id=scan.id,
        requested_url=scan.requested_url,
        final_url=scan.final_url,
        page_title=scan.page_title,
        status=scan.status,
        error_message=scan.error_message,
        score_overall=scan.score_overall,
        total_violations=scan.total_violations,
        critical_count=scan.critical_count,
        serious_count=scan.serious_count,
        moderate_count=scan.moderate_count,
        minor_count=scan.minor_count,
        passed_count=scan.passed_count,
        incomplete_count=scan.incomplete_count,
        manual_review_count=scan.manual_review_count,
        duration_ms=scan.duration_ms,
        created_at=scan.created_at,
        completed_at=scan.completed_at,
    )


def build_scan_detail(scan: Scan) -> ScanDetailDTO:
    """Convert an ORM Scan (with loaded relations) into ScanDetailDTO."""
    breakdown_raw = json.loads(scan.score_breakdown_json) if scan.score_breakdown_json else []
    wcag_raw = json.loads(scan.wcag_summary_json) if scan.wcag_summary_json else {}

    issues = [
        IssueDTO(
            id=i.id,
            source=i.source,
            rule_id=i.rule_id,
            title=i.title,
            description=i.description,
            severity=i.severity,
            confidence=i.confidence,
            wcag_criterion=i.wcag_criterion,
            wcag_level=i.wcag_level,
            selector=i.selector,
            evidence=json.loads(i.evidence_json) if i.evidence_json else {},
            before_code=i.before_code,
            after_code=i.after_code,
            fix_explanation=i.fix_explanation,
            fix_type=i.fix_type,
        )
        for i in scan.issues
    ]

    outcomes = [
        CheckOutcomeDTO(
            id=o.id,
            category=o.category,
            wcag_criterion=o.wcag_criterion,
            check_name=o.check_name,
            outcome=o.outcome,
            details=o.details,
        )
        for o in scan.check_outcomes
    ]

    summary = _to_summary(scan)
    return ScanDetailDTO(
        **summary.model_dump(),
        score_breakdown=[CategoryScoreDTO(**c) for c in breakdown_raw],
        wcag_summary=wcag_raw,
        issues=issues,
        check_outcomes=outcomes,
    )


@router.post("/scans", response_model=ScanDetailDTO, status_code=status.HTTP_201_CREATED)
def create_scan(
    payload: ScanCreateRequest,
    db: Session = Depends(get_db),
) -> ScanDetailDTO:
    """Validate URL, execute real Playwright accessibility scan, and persist result."""
    settings = get_settings()
    try:
        validated_url = validate_scan_url(
            payload.url,
            allow_loopback=settings.allow_loopback_for_tests,
            resolve_dns=True,
        )
    except UrlValidationError as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(exc),
        ) from exc

    scan = Scan(requested_url=validated_url, status="running")
    db.add(scan)
    db.commit()
    db.refresh(scan)

    try:
        result = run_accessibility_scan(
            validated_url,
            check_keyboard=payload.check_keyboard,
            timeout_seconds=payload.timeout_seconds,
        )
    except UrlValidationError as exc:
        scan.status = "failed"
        scan.error_message = str(exc)
        scan.completed_at = datetime.now(timezone.utc)
        db.commit()
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    except Exception as exc:
        scan.status = "failed"
        scan.error_message = f"Scan failed: {exc.__class__.__name__}"
        scan.completed_at = datetime.now(timezone.utc)
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Unable to scan the requested website. Verify the URL is reachable and try again.",
        ) from exc

    scan.final_url = result["final_url"]
    scan.page_title = result["page_title"]
    scan.status = "completed"
    scan.score_overall = result["score_overall"]
    scan.score_breakdown_json = json.dumps(result["score_breakdown"])
    scan.wcag_summary_json = json.dumps(result["wcag_summary"])
    scan.total_violations = result["total_violations"]
    scan.critical_count = result["critical_count"]
    scan.serious_count = result["serious_count"]
    scan.moderate_count = result["moderate_count"]
    scan.minor_count = result["minor_count"]
    scan.passed_count = result["passed_count"]
    scan.incomplete_count = result["incomplete_count"]
    scan.manual_review_count = result["manual_review_count"]
    scan.duration_ms = result["duration_ms"]
    scan.completed_at = datetime.now(timezone.utc)

    for item in result["issues"]:
        db.add(
            Issue(
                scan_id=scan.id,
                source=item["source"],
                rule_id=item["rule_id"],
                title=item["title"],
                description=item["description"],
                severity=item["severity"],
                confidence=item["confidence"],
                wcag_criterion=item["wcag_criterion"],
                wcag_level=item["wcag_level"],
                selector=item.get("selector"),
                evidence_json=json.dumps(item.get("evidence") or {}),
                before_code=item.get("before_code"),
                after_code=item.get("after_code"),
                fix_explanation=item.get("fix_explanation"),
                fix_type=item.get("fix_type", "illustrative"),
            )
        )

    for outcome in result["check_outcomes"]:
        db.add(
            CheckOutcome(
                scan_id=scan.id,
                category=outcome["category"],
                wcag_criterion=outcome["wcag_criterion"],
                check_name=outcome["check_name"],
                outcome=outcome["outcome"],
                details=outcome.get("details"),
            )
        )

    db.commit()
    db.refresh(scan)
    return build_scan_detail(scan)


@router.get("/scans", response_model=ScanListResponse)
def list_scans(
    search: str | None = Query(default=None, max_length=200),
    status_filter: str | None = Query(default=None, alias="status"),
    sort: str = Query(default="created_at", pattern="^(created_at|score_overall|total_violations)$"),
    order: str = Query(default="desc", pattern="^(asc|desc)$"),
    limit: int = Query(default=25, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
) -> ScanListResponse:
    """Return paginated scan history with search, filtering, and sorting."""
    stmt = select(Scan)
    count_stmt = select(func.count(Scan.id))

    if search:
        pattern = f"%{search.strip()}%"
        cond = or_(Scan.requested_url.ilike(pattern), Scan.page_title.ilike(pattern))
        stmt = stmt.where(cond)
        count_stmt = count_stmt.where(cond)

    if status_filter:
        stmt = stmt.where(Scan.status == status_filter)
        count_stmt = count_stmt.where(Scan.status == status_filter)

    sort_col = {
        "created_at": Scan.created_at,
        "score_overall": Scan.score_overall,
        "total_violations": Scan.total_violations,
    }[sort]
    stmt = stmt.order_by(desc(sort_col) if order == "desc" else asc(sort_col))
    stmt = stmt.offset(offset).limit(limit)

    items = db.scalars(stmt).all()
    total = db.scalar(count_stmt) or 0
    return ScanListResponse(
        items=[_to_summary(s) for s in items],
        total=total,
        limit=limit,
        offset=offset,
    )


@router.get("/scans/{scan_id}", response_model=ScanDetailDTO)
def get_scan(scan_id: str, db: Session = Depends(get_db)) -> ScanDetailDTO:
    """Return full details for a single persisted scan."""
    scan = db.get(Scan, scan_id)
    if scan is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Scan not found.")
    return build_scan_detail(scan)


@router.get("/scans/{scan_id}/issues", response_model=list[IssueDTO])
def list_scan_issues(
    scan_id: str,
    severity: str | None = Query(default=None),
    wcag: str | None = Query(default=None),
    source: str | None = Query(default=None),
    confidence: str | None = Query(default=None),
    q: str | None = Query(default=None, max_length=200),
    db: Session = Depends(get_db),
) -> list[IssueDTO]:
    """Return filterable accessibility issues for a scan."""
    if db.get(Scan, scan_id) is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Scan not found.")

    stmt = select(Issue).where(Issue.scan_id == scan_id)
    if severity:
        stmt = stmt.where(Issue.severity == severity.lower())
    if wcag:
        stmt = stmt.where(Issue.wcag_criterion == wcag.strip())
    if source:
        stmt = stmt.where(Issue.source == source.lower())
    if confidence:
        stmt = stmt.where(Issue.confidence == confidence.lower())
    if q:
        pattern = f"%{q.strip()}%"
        stmt = stmt.where(
            or_(
                Issue.title.ilike(pattern),
                Issue.description.ilike(pattern),
                Issue.selector.ilike(pattern),
                Issue.rule_id.ilike(pattern),
            )
        )

    rows = db.scalars(stmt).all()
    return [
        IssueDTO(
            id=i.id,
            source=i.source,
            rule_id=i.rule_id,
            title=i.title,
            description=i.description,
            severity=i.severity,
            confidence=i.confidence,
            wcag_criterion=i.wcag_criterion,
            wcag_level=i.wcag_level,
            selector=i.selector,
            evidence=json.loads(i.evidence_json) if i.evidence_json else {},
            before_code=i.before_code,
            after_code=i.after_code,
            fix_explanation=i.fix_explanation,
            fix_type=i.fix_type,
        )
        for i in rows
    ]


@router.delete("/scans/{scan_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_scan(scan_id: str, db: Session = Depends(get_db)) -> None:
    """Delete a stored scan and all associated findings."""
    scan = db.get(Scan, scan_id)
    if scan is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Scan not found.")
    db.delete(scan)
    db.commit()


@router.get("/wcag/criteria", response_model=list[WcagCriterionDTO])
def get_wcag_criteria() -> list[WcagCriterionDTO]:
    """Return the WCAG 2.2 AA reference criteria tracked by AccessAudit."""
    return [WcagCriterionDTO(**c) for c in list_wcag_criteria()]
