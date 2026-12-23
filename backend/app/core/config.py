"""Application settings loaded from environment variables."""

from functools import lru_cache
from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Typed runtime settings for the AccessAudit backend."""

    model_config = SettingsConfigDict(
        env_prefix="ACCESSAUDIT_",
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "AccessAudit API"
    version: str = "1.0.0"
    env: str = "development"
    host: str = "0.0.0.0"
    port: int = 8000

    cors_origins: str = "http://localhost:8080,http://127.0.0.1:8080"
    database_url: str = "sqlite:///./accessaudit.db"

    scan_timeout_seconds: int = Field(default=30, ge=5, le=120)
    max_keyboard_tabs: int = Field(default=40, ge=5, le=150)

    # Strictly disabled by default to enforce SSRF protection.
    allow_loopback_for_tests: bool = False

    # Optional: path to a local axe.min.js bundle.
    axe_script_path: str = ""

    @property
    def cors_origin_list(self) -> list[str]:
        """Parse comma-separated CORS origins cleanly."""
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    """Return cached settings instance."""
    return Settings()
