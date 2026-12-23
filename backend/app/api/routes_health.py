"""Health and readiness endpoints."""

import importlib.util
from fastapi import APIRouter

from app.core.config import get_settings
from app.scanner.axe_runner import resolve_axe_script_path

router = APIRouter(prefix="/api/v1", tags=["health"])


@router.get("/health")
def health_check() -> dict[str, object]:
    """Return service health and scanning engine readiness."""
    settings = get_settings()
    playwright_installed = importlib.util.find_spec("playwright") is not None
    reportlab_installed = importlib.util.find_spec("reportlab") is not None
    axe_ready = resolve_axe_script_path() is not None
    return {
        "status": "ok",
        "service": settings.app_name,
        "version": settings.version,
        "environment": settings.env,
        "dependencies": {
            "playwright": playwright_installed,
            "reportlab": reportlab_installed,
            "axe_core": axe_ready,
        },
    }
