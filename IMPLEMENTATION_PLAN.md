# AccessAudit — Implementation Plan

> **Template:** `Common-Template` (`Source-Code/`, `apk/`, `assets/`, `setup/`)  
> **Primary Platform:** Flutter Web · **Mobile Delivery:** Android APK (`apk/accessaudit-1.0.0.apk`)  
> **Project / Package:** `access_audit` (`com.example.access_audit`)  
> **Primary Standard:** WCAG 2.2 Level AA (with AAA contrast reported as informational)

---

## 1. Goal, Statement & Outcome

**Statement:** AccessAudit is a web accessibility checker designed for developers. It scans websites for missing alternative text, poor colour contrast, keyboard accessibility problems, and unlabelled form fields, evaluates findings against WCAG 2.2 AA guidelines, calculates a transparent 0–100 accessibility score, and provides code-level fix recommendations.

**Outcome:** A developer can enter a website URL, trigger a real backend accessibility scan (Playwright + Chromium + axe-core + custom checks), inspect detailed violations and evidence, copy code-level before/after fixes, review searchable scan history stored in SQLite, and export PDF and JSON reports—using a responsive Material 3 Flutter Web and Android APK client.

> **Disclaimer:** AccessAudit provides an automated + heuristic accessibility assessment with manual-review guidance. It is **not** an official WCAG conformance certification.

---

## 2. Application Architecture

```mermaid
flowchart LR
    UI["Flutter Frontend (Web & Android APK)\nSource-Code/"]
    API["FastAPI REST API\nbackend/app/"]
    SSRF["URL Validator & SSRF Guard"]
    ENG["Scanning Engine\nPlaywright + Chromium + axe-core\n+ Custom Analyzers"]
    WCAG["WCAG 2.2 AA Mapper\n& Scoring Engine"]
    DB[("SQLite Database\nSQLAlchemy ORM")]
    REP["Report Generator\nPDF (ReportLab) & JSON"]

    UI <-->|HTTPS / JSON REST| API
    API --> SSRF
    SSRF --> ENG
    ENG --> WCAG
    WCAG --> DB
    DB --> API
    DB --> REP
    REP --> API
```

**Separation of concerns:**
- **`Source-Code/`** — Flutter client (Web primary + Android APK compatible). Never embeds Chromium or scrapes websites directly. Includes local offline cache (`shared_preferences`) of the latest API settings and recent scan summaries so the app remains usable when the backend is unreachable.
- **`backend/`** — Python FastAPI service hosting URL/SSRF validation, Playwright + Chromium scanning, axe-core injection, custom analyzers (alt text, colour contrast, form labels, keyboard traversal), WCAG mapping, scoring, SQLite persistence, and PDF/JSON report export. *(Default location chosen to keep Flutter in `Source-Code/` and avoid mixing Python inside `Source-Code/`.)*
- **Android APK connectivity:** Because Playwright/Chromium/axe-core require a desktop/server Python runtime, the Android APK connects to a configurable FastAPI `API_BASE_URL` (via `--dart-define=API_BASE_URL=...` or editable in **Settings**).

---

## 3. Repository & Folder Structure

```text
Common-Template/
├── .agents/skills.json              # Antigravity pointer to setup/.agents/skills
├── .gitignore                       # Template ignores + backend venv/db/cache
├── CHANGELOG.md                     # Mandatory 2-commit progression changelog
├── IMPLEMENTATION_PLAN.md           # This document
├── opencode.json                    # OpenCode skill/instruction/command wiring
├── PROMPT.md                        # Template rules (preserved)
├── README.md                        # Updated at Stage 25 with full docs
├── apk/                             # Release APK output (not committed by default)
│   └── README.md
├── assets/
│   ├── README.md
│   └── screenshots/                 # Genuine milestone screenshots (01–06)
├── setup/                           # Template commit agent & Windows keylogger (preserved)
├── backend/                         # Python FastAPI backend & scanning engine
│   ├── .env.example
│   ├── requirements.txt
│   ├── app/
│   │   ├── main.py                  # FastAPI entry point, CORS, error handlers
│   │   ├── core/
│   │   │   ├── config.py            # Environment settings
│   │   │   └── security.py          # Strict URL validation & SSRF protection
│   │   ├── api/
│   │   │   ├── routes_health.py
│   │   │   ├── routes_scans.py
│   │   │   └── routes_reports.py
│   │   ├── db/
│   │   │   ├── database.py          # SQLAlchemy engine & session management
│   │   │   └── models.py            # Scan, Issue, CategoryScore, PassedCheck models
│   │   ├── schemas/
│   │   │   └── scan.py              # Pydantic request/response DTOs
│   │   ├── scanner/
│   │   │   ├── engine.py            # Safe Playwright Chromium orchestration
│   │   │   ├── axe_runner.py        # axe-core script execution
│   │   │   ├── alt_text_check.py    # Custom image alt text analyzer
│   │   │   ├── contrast_check.py    # Relative luminance WCAG contrast analyzer
│   │   │   ├── form_check.py        # Accessible-name form control analyzer
│   │   │   ├── keyboard_check.py    # Bounded Tab/Shift+Tab/trap/Escape checks
│   │   │   ├── fix_suggestions.py   # Before/after code fixes & CSS replacements
│   │   │   ├── wcag_mapper.py       # WCAG 2.2 AA criterion catalog & mapper
│   │   │   └── scoring.py           # Transparent 0–100 scoring engine
│   │   └── reports/
│   │       ├── pdf_generator.py     # ReportLab PDF builder
│   │       └── json_generator.py    # Structured JSON exporter
│   └── tests/
│       ├── fixtures/                # Controlled test HTML with known issues
│       ├── test_api.py
│       ├── test_security_ssrf.py
│       ├── test_alt_text.py
│       ├── test_contrast.py
│       ├── test_forms.py
│       ├── test_keyboard.py
│       ├── test_wcag_scoring.py
│       ├── test_reports.py
│       └── test_e2e_scan.py
└── Source-Code/                     # Flutter Web & Android application
    ├── pubspec.yaml
    ├── analysis_options.yaml
    ├── android/
    ├── web/
    ├── lib/
    │   ├── main.dart
    │   ├── app.dart                 # MaterialApp, routing, theme mode state
    │   ├── core/
    │   │   ├── config/app_config.dart
    │   │   ├── constants/wcag_constants.dart
    │   │   ├── theme/app_colors.dart
    │   │   ├── theme/app_theme.dart # Material 3 light & dark themes
    │   │   ├── utils/url_validator.dart
    │   │   └── utils/formatters.dart
    │   ├── models/
    │   │   ├── scan_summary.dart
    │   │   ├── scan_result.dart
    │   │   ├── accessibility_issue.dart
    │   │   ├── wcag_criterion.dart
    │   │   └── dashboard_stats.dart
    │   ├── services/
    │   │   ├── api_service.dart     # REST client with timeout & error handling
    │   │   ├── local_cache_service.dart # Offline-first cache & settings storage
    │   │   └── report_download_service.dart # Platform-aware PDF/JSON export
    │   ├── state/
    │   │   └── app_controller.dart  # ChangeNotifier/Provider-style app state
    │   ├── widgets/
    │   │   ├── app_shell.dart       # Responsive sidebar + bottom/rail navigation
    │   │   ├── access_audit_logo.dart
    │   │   ├── metric_card.dart
    │   │   ├── score_gauge.dart
    │   │   ├── severity_badge.dart
    │   │   ├── issue_chart.dart
    │   │   ├── code_fix_card.dart   # Before/after syntax-styled copyable card
    │   │   ├── url_scan_input.dart
    │   │   ├── state_views.dart     # Loading, empty, error, offline banners
    │   │   └── status_chip.dart
    │   └── screens/
    │       ├── dashboard_screen.dart
    │       ├── scanner_screen.dart
    │       ├── results_screen.dart
    │       ├── issue_explorer_screen.dart
    │       ├── code_fixes_screen.dart
    │       ├── history_screen.dart
    │       ├── reports_screen.dart
    │       └── settings_screen.dart
    └── test/
        ├── widget_test.dart
        ├── navigation_test.dart
        ├── url_validator_test.dart
        ├── api_service_test.dart
        └── screens_test.dart
```

---

## 4. Technology Stack

| Layer | Technology | Rationale |
| :--- | :--- | :--- |
| **Frontend** | Flutter, Dart, Material 3 (`android,web`) | Single codebase for Flutter Web (primary) and Android APK delivery |
| **State & Networking** | `http`, `shared_preferences`, `ChangeNotifier` | Lightweight, stable, minimal dependencies |
| **Charts / UI** | Custom accessible painters / `fl_chart` (if compatible) | Clear data visuals with semantic labels and tabular fallbacks |
| **Backend** | Python 3.12, FastAPI, Uvicorn, Pydantic v2 | Fast typed REST API with built-in OpenAPI docs |
| **Scanning Engine** | Playwright (Chromium) + `axe-core` + custom JS/Python analyzers | Real rendered DOM inspection, computed styles, keyboard focus traversal |
| **Database** | SQLite + SQLAlchemy 2.x | Zero-config reliable local persistence for scans & findings |
| **Reports** | ReportLab (PDF) + Python `json` | Pure-Python PDF generation (no GTK/Cairo system dependency on Windows) |
| **Testing** | `flutter analyze`, `flutter test`, `pytest`, Playwright E2E | Automated validation across backend, engine, API, and UI |

---

## 5. Theme, Branding & Frontend Screens

**Brand Identity:** AccessAudit — clean developer-tool aesthetic.
- **Primary Palette (Material 3 Light & Dark, WCAG AA contrast checked):**
  - Deep Navy: `#0B1F3A`
  - Action Blue: `#2563EB` (dark mode accent: `#60A5FA`)
  - Surface / White: `#F8FAFC` / `#FFFFFF` (dark mode: `#0F172A` / `#1E293B`)
  - Subtle Green (pass/healthy): `#15803D` (dark mode: `#4ADE80`)
  - Semantic Severity Colours: Critical `#B91C1C`, Serious `#C2410C`, Moderate `#A16207`, Minor `#1D4ED8`

**Navigation Structure:**
- **Desktop / Wide Web (≥ 1024 px):** Collapsible left sidebar + top bar (search/status/theme toggle).
- **Tablet (600–1023 px):** Navigation rail + compact top bar.
- **Mobile / APK (< 600 px):** Bottom navigation bar (5 primary items: Dashboard, Scan, History, Reports, Settings) + drawer/in-app routes to Results, Issue Explorer, and Code Fixes.

| Screen | Purpose (One Line) |
| :--- | :--- |
| **Dashboard** | KPI cards (scans, issues, critical, avg score), URL quick-scan box, severity chart, recent scans, and clearly labelled demo-state banner when no backend scans exist yet. |
| **Website Scanner** | Validated HTTP/HTTPS URL input, scan options (keyboard traversal toggle, timeout), live progress status, SSRF/network error handling. |
| **Scan Results** | Target URL/title/date, 0–100 score gauge, category breakdown, severity counts, passed checks, inconclusive & manual-review counts, export actions. |
| **Issue Explorer** | Filterable, searchable, keyboard-accessible list of violations (severity, WCAG criterion, category) with expandable selectors, evidence, and impact. |
| **Code Fix Suggestions** | Side-by-side / stacked before-and-after HTML/CSS/ARIA examples, calculated contrast replacements, verified vs illustrative tag, copy-to-clipboard. |
| **Scan History** | Persistent SQLite scan list with search, status/score filters, sorting, and one-click re-open of previous reports. |
| **Reports** | Preview and export stored scan results in PDF and JSON formats (with local save/download/share feedback). |
| **Settings** | Backend API base URL (crucial for Android APK), theme mode (Light / Dark / System), request timeout, offline cache management, scoring disclaimer. |

---

## 6. Database Design (SQLite + SQLAlchemy)

- **`scans`**: `id` (UUID PK), `requested_url`, `final_url`, `page_title`, `status` (`queued` | `running` | `completed` | `failed`), `error_message`, `score_overall` (0–100 nullable), `score_breakdown_json`, `total_violations`, `critical_count`, `serious_count`, `moderate_count`, `minor_count`, `passed_count`, `incomplete_count`, `manual_review_count`, `wcag_summary_json`, `duration_ms`, `created_at`, `completed_at`.
- **`issues`**: `id` (PK), `scan_id` (FK → `scans.id`, cascade delete), `source` (`axe` | `alt_text` | `contrast` | `form` | `keyboard`), `rule_id`, `title`, `description`, `severity` (`critical` | `serious` | `moderate` | `minor`), `confidence` (`confirmed` | `inconclusive` | `manual_review`), `wcag_criterion`, `wcag_level`, `selector`, `evidence_json`, `before_code`, `after_code`, `fix_explanation`, `fix_type` (`verified` | `illustrative`).
- **`check_outcomes`**: `id` (PK), `scan_id` (FK → `scans.id`, cascade delete), `category`, `wcag_criterion`, `check_name`, `outcome` (`pass` | `fail` | `incomplete` | `not_applicable` | `manual_review`), `details`.

No website credentials, cookies, form values, or personal data are persisted.

---

## 7. Backend API Structure

| Method | Endpoint | Purpose |
| :--- | :--- | :--- |
| `GET` | `/api/v1/health` | Service health, DB status, Playwright readiness check |
| `POST` | `/api/v1/scans` | Validate URL (with SSRF guard), run scan, persist & return result |
| `GET` | `/api/v1/scans` | Paginated scan history (`search`, `status`, `sort`, `order`) |
| `GET` | `/api/v1/scans/{scan_id}` | Full scan details, category scores, WCAG summary, check outcomes |
| `GET` | `/api/v1/scans/{scan_id}/issues` | Filterable issues (`severity`, `wcag`, `source`, `confidence`, `q`) |
| `DELETE` | `/api/v1/scans/{scan_id}` | Delete a stored scan and its child findings |
| `GET` | `/api/v1/scans/{scan_id}/report/json` | Download structured JSON report |
| `GET` | `/api/v1/scans/{scan_id}/report/pdf` | Download ReportLab-generated PDF report |
| `GET` | `/api/v1/wcag/criteria` | WCAG 2.2 AA reference catalog used by AccessAudit |

**Security & SSRF Protection (`core/security.py`):**
- Accept only `http://` and `https://` schemes; block embedded credentials (`user:pass@host`).
- Resolve DNS and reject loopback (`127.0.0.0/8`, `::1`), private RFC1918 (`10/8`, `172.16/12`, `192.168/16`), link-local/cloud metadata (`169.254.0.0/16`, `169.254.169.254`), multicast, unspecified, and reserved IP ranges.
- Re-validate every redirect destination and abort requests targeting blocked IPs inside Playwright route interception.
- Run Chromium in an isolated browser context per scan with strict timeouts, disabled downloads/popups, and guaranteed cleanup.
- Safe CORS allowlist via environment config, Pydantic validation, and sanitized error messages (no stack traces leaked).
- Local test fixture server is only allowed when explicitly enabled via a dedicated test-only flag (`ACCESSAUDIT_ALLOW_LOOPBACK_FOR_TESTS=true`, default `false`).

---

## 8. Scanning Workflow & WCAG 2.2 AA Methodology

**Scanning sequence:**
1. Validate URL syntax & SSRF rules (initial host + DNS).
2. Launch isolated Chromium context with route-level SSRF interception and navigation timeout.
3. Navigate, wait for DOM stabilization, record `final_url` and `page_title`.
4. Inject & run bundled `axe-core` for baseline violations, passes, incomplete, and inapplicable checks.
5. Run custom analyzers:
   - **Image Alt Text (`alt_text_check.py`)**: Missing `alt`, inappropriate filename/placeholder alt (`image.png`, `img123`), linked images without accessible name, while respecting valid decorative `alt=""` (`role="presentation"` / non-interactive decorative images).
   - **Colour Contrast (`contrast_check.py`)**: WCAG relative luminance formula $L = 0.2126R + 0.7152G + 0.0722B$, ratio $(L_1 + 0.05)/(L_2 + 0.05)$. Evaluates normal text (4.5:1 AA / 7:1 AAA), large text (3.0:1 AA / 4.5:1 AAA), and relevant UI components (3.0:1). Accounts for inherited backgrounds and alpha compositing; marks gradient/image/ambiguous backgrounds as `inconclusive`.
   - **Form Accessibility (`form_check.py`)**: Inspects `input`, `textarea`, `select`, `checkbox`, `radio`, `search`, and `button` elements; checks `<label for>`, wrapping `<label>`, `aria-label`, `aria-labelledby`, `title`, and button text/image alt; avoids false positives on hidden/submit-with-value controls.
   - **Keyboard Accessibility (`keyboard_check.py`)**: Bounded `Tab` / `Shift+Tab` traversal, active element tracking, focus indicator style delta detection, duplicate/looping trap heuristic, modal/dialog focus & `Escape` behaviour. Distinguishes confirmed failures from `manual_review` recommendations.
6. Map findings to WCAG 2.2 AA criteria: `1.1.1`, `1.4.3`, `1.4.11`, `2.1.1`, `2.1.2`, `2.4.7`, `2.4.11`, `3.3.2`, `4.1.2`.
7. Calculate transparent 0–100 AccessAudit score + category scores.
8. Persist scan, issues, and check outcomes in SQLite; return structured response.

**Scoring Methodology (0–100, transparent & non-certification):**
- Only **applicable automated checks** contribute (`not_applicable`, `incomplete`, and `manual_review` are never counted as passes).
- Each category (`Perceivable / Alt Text`, `Contrast`, `Forms & Labels`, `Keyboard & Focus`, `ARIA & Semantics`) computes a weighted pass rate penalized by confirmed violation severity (`critical`: 15, `serious`: 8, `moderate`: 4, `minor`: 1.5, bounded per unique rule/element ratio so large pages scale fairly).
- Overall score combines weighted category scores into an integer `0–100` alongside full numerator/denominator transparency and an explicit disclaimer.

---

## 9. Testing Strategy

- **Backend Unit & API (`pytest`):** URL validation, SSRF IP/DNS/redirect blocking, alt text rules (incl. decorative images), WCAG contrast math (AA/AAA + alpha + inconclusive), form accessible names, keyboard trap heuristics, WCAG mapping accuracy, scoring invariants (untested ≠ pass), SQLite CRUD & error handling, JSON/PDF report output validity.
- **Controlled End-to-End Test Site:** Local fixture HTML containing intentional missing alt, decorative `alt=""`, low-contrast text, unlabelled inputs, labelled inputs, and a keyboard trap; scanned end-to-end via Playwright.
- **Flutter (`flutter analyze` + `flutter test`):** URL validator tests, API service mock/error/timeout tests, widget & navigation tests, light/dark theme checks, form validation, and self-accessibility semantic checks (Stage 23).

---

## 10. Deployment Strategy

- **Local Dev:** FastAPI via `uvicorn app.main:app --host 0.0.0.0 --port 8000`; Flutter Web via `flutter run -d chrome --web-port=8080`.
- **Web Release:** `flutter build web --release` serving static assets behind Nginx/CDN pointing to FastAPI API.
- **Android APK Delivery:** `flutter build apk --release --dart-define=API_BASE_URL=<backend_url>` → copied to `apk/accessaudit-1.0.0.apk` (kept out of Git unless approved).
- **Backend Production:** Containerized Python + Playwright Chromium service behind HTTPS reverse proxy with strict CORS, rate limiting, and non-root browser sandbox flags.

---

## 11. Development Milestones (25 Checkpoints) & Screenshot Map

| Phase | Stage / Checkpoint | Deliverable | Screenshot |
| :--- | :--- | :--- | :--- |
| **A** | **Stage 1** | Repository, template & environment inspection *(completed)* | — |
| **B** | **Stage 2** | `IMPLEMENTATION_PLAN.md` *(current checkpoint)* | — |
| **C** | **Stage 3** | Flutter app skeleton in `Source-Code/` + FastAPI skeleton in `backend/` | — |
| **C** | **Stage 4** | Material 3 light/dark theme, routing, responsive base components | — |
| **C** | **Stage 5** | AccessAudit logo, branding, sidebar/rail/bottom navigation shell | — |
| **C** | **Stage 6** | Dashboard screen with KPI cards, chart, recent history, demo banner | `01-dashboard.png` |
| **C** | **Stage 7** | URL input validation, duplicate-submit guard, loading/error states | — |
| **C** | **Stage 8** | FastAPI backend, Pydantic schemas, CORS, health/scan routes, SSRF guard | — |
| **D** | **Stage 9** | Playwright + Chromium + axe-core scanning engine | — |
| **D** | **Stage 10** | Missing image alternative text analyzer | — |
| **D** | **Stage 11** | WCAG relative-luminance colour contrast analyzer | — |
| **D** | **Stage 12** | Form control accessible-name analyzer | — |
| **D** | **Stage 13** | Bounded keyboard navigation, focus & trap analyzer | — |
| **D** | **Stage 14** | WCAG 2.2 AA criterion catalog & mapper | — |
| **E** | **Stage 15** | Flutter ↔ FastAPI integration (scan, poll/fetch, timeout, errors) | `02-scanner.png` |
| **E** | **Stage 16** | Detailed Scan Results dashboard with score & severity visuals | `03-results.png` |
| **E** | **Stage 17** | Filterable, searchable Accessibility Issue Explorer | `04-issue-explorer.png` |
| **E** | **Stage 18** | Code-level fix suggestions with before/after copyable snippets | — |
| **E** | **Stage 19** | Transparent 0–100 accessibility scoring engine + unit tests | — |
| **E** | **Stage 20** | SQLite persistence, scan history search/filter/sort | `05-history-reports.png` |
| **F** | **Stage 21** | PDF (ReportLab) & JSON report export from stored scans | — |
| **F** | **Stage 22** | Responsive UI polish (desktop/tablet/mobile), no overflow | `06-responsive-dark.png` |
| **F** | **Stage 23** | AccessAudit self-accessibility audit & fixes | — |
| **F** | **Stage 24** | Full testing (`flutter analyze`, `flutter test`, `pytest`, E2E fixture site) | — |
| **F** | **Stage 25** | Final review, `README.md`, Web release build, Android APK build, final report | — |

Every checkpoint ends with verification output, changed-file list, approval prompt, and **2 Git commits** via `commit-progression-changelog-builder` (change commit + `docs(changelog): record progression for <hash>`).

---

## 12. Risks, Missing Dependencies & Open Questions

| Item | Status / Impact | Mitigation / Action Needed |
| :--- | :--- | :--- |
| **Git remote mismatch** | `origin` points to `Common-Template.git`, prompt names `25BCS115.git` | Confirm target remote before pushing any commits |
| **Flutter & Dart SDK missing** | Blocks Stages 3–7, 15–18, 22–25, Web & APK builds | Install Flutter SDK (via `winget`/official zip) and add to `PATH` |
| **JDK & Android SDK missing** | Blocks `flutter build apk --release` (`apk/accessaudit-1.0.0.apk`) | Install OpenJDK 17 + Android Command-Line Tools / SDK (`platform-tools`, `build-tools`, Android platform) |
| **Backend Python deps missing** | Blocks FastAPI, Playwright, SQLite ORM, PDF export | Install `fastapi`, `uvicorn`, `pydantic`, `playwright`, `sqlalchemy`, `reportlab`, `httpx` + `playwright install chromium` |
| **Android APK backend access** | APK cannot run Chromium/Playwright locally | APK connects to configurable FastAPI `API_BASE_URL` (e.g., LAN IP / emulator `10.0.2.2:8000` / hosted HTTPS URL) |
| **Windows keylogger not built** | `cl.exe` missing; `check.ps1` reports `NOT BUILT` | Leave honest note in changelog Keylogger Report unless VS C++ Build Tools are installed |
| **SPA / JS-heavy / blocked sites** | Anti-bot/auth walls or canvas text may limit automation | Report `incomplete` / `manual_review` instead of false pass/fail results |
