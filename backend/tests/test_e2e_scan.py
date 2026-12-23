"""End-to-end Playwright + axe-core + SQLite test against a local HTML fixture."""

from __future__ import annotations

from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import threading

from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

from app.core.config import get_settings
from app.db.database import Base
from app.db.models import Scan
from app.reports.json_generator import build_json_report
from app.reports.pdf_generator import build_pdf_report
from app.api.routes_scans import build_scan_detail
from app.scanner.engine import run_accessibility_scan
from app.db.models import CheckOutcome, Issue
import json


class _QuietHandler(SimpleHTTPRequestHandler):
    def log_message(self, format: str, *args) -> None:  # noqa: A002
        return


def test_e2e_scan_against_controlled_fixture(monkeypatch, tmp_path: Path) -> None:
    fixtures_dir = Path(__file__).resolve().parent / "fixtures"
    handler = partial(_QuietHandler, directory=str(fixtures_dir))
    server = ThreadingHTTPServer(("127.0.0.1", 0), handler)
    port = server.server_address[1]
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()

    try:
        settings = get_settings()
        monkeypatch.setattr(settings, "allow_loopback_for_tests", True)

        url = f"http://127.0.0.1:{port}/sample_page.html"
        result = run_accessibility_scan(url, check_keyboard=True, timeout_seconds=20)

        assert result["page_title"] == "AccessAudit Test Fixture"
        assert result["score_overall"] is not None
        assert 0 <= result["score_overall"] <= 100

        rule_ids = {i["rule_id"] for i in result["issues"]}
        assert "img-missing-alt" in rule_ids
        assert "color-contrast-aa" in rule_ids
        assert "form-control-unlabelled" in rule_ids
        assert "button-name-missing" in rule_ids
        assert "positive-tabindex" in rule_ids
        assert "clickable-non-interactive" in rule_ids

        # Persist into a temporary SQLite DB and verify JSON + PDF export
        db_path = tmp_path / "test_e2e.db"
        engine = create_engine(f"sqlite:///{db_path}", future=True)
        Base.metadata.create_all(bind=engine)
        Session = sessionmaker(bind=engine, future=True)
        with Session() as db:
            scan = Scan(
                requested_url=result["requested_url"],
                final_url=result["final_url"],
                page_title=result["page_title"],
                status="completed",
                score_overall=result["score_overall"],
                score_breakdown_json=json.dumps(result["score_breakdown"]),
                wcag_summary_json=json.dumps(result["wcag_summary"]),
                total_violations=result["total_violations"],
                critical_count=result["critical_count"],
                serious_count=result["serious_count"],
                moderate_count=result["moderate_count"],
                minor_count=result["minor_count"],
                passed_count=result["passed_count"],
                incomplete_count=result["incomplete_count"],
                manual_review_count=result["manual_review_count"],
                duration_ms=result["duration_ms"],
            )
            db.add(scan)
            db.commit()
            db.refresh(scan)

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
            for out in result["check_outcomes"]:
                db.add(
                    CheckOutcome(
                        scan_id=scan.id,
                        category=out["category"],
                        wcag_criterion=out["wcag_criterion"],
                        check_name=out["check_name"],
                        outcome=out["outcome"],
                        details=out.get("details"),
                    )
                )
            db.commit()
            db.refresh(scan)

            detail = build_scan_detail(scan)
            json_bytes = build_json_report(detail)
            pdf_bytes = build_pdf_report(detail)
            assert b"AccessAudit Accessibility Report" in json_bytes
            assert pdf_bytes.startswith(b"%PDF")
            assert len(pdf_bytes) > 1500
    finally:
        server.shutdown()
        server.server_close()
