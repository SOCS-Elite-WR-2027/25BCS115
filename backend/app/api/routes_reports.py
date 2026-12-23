"""Report download endpoints (JSON and PDF)."""

from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.responses import Response
from sqlalchemy.orm import Session

from app.api.routes_scans import build_scan_detail
from app.db.database import get_db
from app.db.models import Scan
from app.reports.json_generator import build_json_report
from app.reports.pdf_generator import build_pdf_report

router = APIRouter(prefix="/api/v1/scans", tags=["reports"])


@router.get("/{scan_id}/report/json")
def download_json_report(scan_id: str, db: Session = Depends(get_db)) -> Response:
    """Export a persisted scan as a structured JSON report."""
    scan = db.get(Scan, scan_id)
    if scan is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Scan not found.")
    detail = build_scan_detail(scan)
    content = build_json_report(detail)
    filename = f"accessaudit-{scan.id[:8]}.json"
    return Response(
        content=content,
        media_type="application/json",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


@router.get("/{scan_id}/report/pdf")
def download_pdf_report(scan_id: str, db: Session = Depends(get_db)) -> Response:
    """Export a persisted scan as a formatted PDF report."""
    scan = db.get(Scan, scan_id)
    if scan is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Scan not found.")
    detail = build_scan_detail(scan)
    content = build_pdf_report(detail)
    filename = f"accessaudit-{scan.id[:8]}.pdf"
    return Response(
        content=content,
        media_type="application/pdf",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )
