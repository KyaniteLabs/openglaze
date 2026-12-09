# Changelog

All notable changes to OpenGlaze will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed
- The Predictions sidebar destination now renders the Prediction Market panel
  instead of leaving previous Studio content visible; `switchView()` handles
  `predictions`, tears down any active Studio panel when leaving Studio, resets
  stale Predictions state on re-entry, routes Prediction Market requests through
  the API client so the simple-auth token is sent and the leaderboard loads on
  mount, guards async updates against detached panels, and bumps the
  service-worker cache to `openglaze-v7`.
- Tertiary text (placeholder lines, field labels, hints and table headers drawn
  in the app's lightest grey) now meets WCAG 2.2 AA. The shared grey was
  2.39-2.78:1 on the page's white and warm-tinted surfaces; it is now
  `#737373` (4.74:1 on white), and the labels that sit on the warm tints use
  the lightest grey that clears 4.5:1 on each tint. The service-worker cache is
  bumped to `openglaze-v6` so returning visitors receive the new styles.
- The Progress sidebar destination now renders its own Progress Dashboard
  (progress bar, tested/total counts, stage breakdown) instead of leaving the
  previous view's content on screen; `switchView()` handles `progress`, the
  dashboard reads `/api/progress` through the API client so the simple-auth
  token is sent, and a fetch that resolves after navigation no longer throws.
  Stage rows are built as DOM nodes (keys stay inert text), and the
  service-worker cache is bumped to `openglaze-v5` so returning visitors on
  the previous cache receive the fix.
- The combination panel's two formula cards no longer run past the panel's
  edge on screens 481 px wide and up: two columns were being squeezed into a
  scroll box narrower than their content on every viewport from 481 to
  1440 px. They also no longer change places between loads. The base glaze's
  card is always on the left and the top glaze's on the right, each labelled
  Base or Top (one card, labelled Base + Top, when both roles use the same
  glaze); the column rule now asks how wide the panel is, not how wide the
  screen is, so the cards stack only when the panel itself is under 480 px.
- The open combination panel now meets WCAG 2.2 AA: its grey labels, surface
  badges, coloured oxide names and warnings are one shade darker, the close
  button is a 24 px target named "Close", and the page has a main heading.
  The service-worker cache is bumped to `openglaze-v6` so returning visitors
  on the previous cache receive these fixes.

## [1.2.0] - 2026-11-29

### Security
- Glaze and combination names are now inserted as text, never parsed as
  markup. A name such as `Lab <img src=x onerror=…>`, typed by anyone who can
  add a glaze or a combination, used to run script in the browser of everyone
  who opened the combination panel or the Studio lab-queue board (and, by the
  same pattern, the glaze grid, the glaze search list, the photo gallery and
  the firing-log heading). One helper, `escapeHTML()`, now wraps every stored
  value in those templates, attributes (`title=`, `alt=`, `value=`) included.
- `safeHTML()` is the only sanitizer entry point. Four components used to
  fall back to the raw string when the DOMPurify script did not load; they
  now go through `safeHTML()`, which falls back to text.
- The DOMPurify script tag is pinned to 3.5.0 and carries a sha384 integrity
  hash, so a different build served from the CDN is refused rather than run.
- The lab-queue, claim, release and my-claims routes answer members of the
  studio only (anonymous callers get 401, other users 403; the queue itself
  returns an empty list to them).
- Swatch colours accept a plain hex value only.
- This corrects the 1.1.0 note "DOMPurify XSS sanitization on all user
  content rendering": the components above did not render through DOMPurify.
  `tests/test_frontend_markup_escape.py` guards the source on every pull
  request; `tests/test_names_as_text_browser.py` proves the behaviour in a
  real browser where Playwright is installed, and
  `tests/test_lab_queue_access.py` guards the route.

### Added
- A command line (`python openglaze_cli.py` with `brief`, `umf`, `batch` and
  `substitutions`), an MCP server (`openglaze_mcp.py`) that offers
  `analyze_glaze_recipe`, `scale_glaze_batch` and
  `suggest_material_substitutions` to agents, and an agent skill under
  `skills/openglaze/` (#116).
- Kama's model provider is configurable: LM Studio (the default), Ollama,
  Anthropic or an OpenAI-compatible cloud endpoint (#51).
- `pyproject.toml` declaring the supported Python floor (`>=3.12`), matching the
  README badge, docs, the 3.12–3.14 CI matrix, and the 3.14 Dockerfile base.
- Docs aligned on the same floor (CONTRIBUTING, FAQ, development, installation
  and `llms.txt` previously said Python 3.11+).
- `PRODUCT.md` and `ARCHITECTURE.md`: a source-backed overview of the product
  and of how its parts fit together (#178, #179).
- The approved OpenGlaze icon and favicon (#173).

### Changed
- License statements now agree with the license the repository ships: the README,
  the templates guide, the FAQ and template metadata all say MIT, and the archived
  Default Studio dataset ships its CC-BY-SA-4.0 text instead of a bare claim.
- Experiment, lab-claim and combination-stage lifecycles are named in one
  module each (`core/experiments/lifecycle.py`, `core/studios/claims.py`,
  `core/combinations/stages.py`); illegal values or moves return 400.
- `server.py` is split into a `webapp/` package (application factory, database
  code and one module per route group), and a size lint runs in CI
  (`scripts/check_sizes.py`: functions of at most 80 lines, files of at most
  1000 lines). When the chemistry engine reports an error, the command line and
  the MCP server answer with the invocation to retry (#175).
- Finish the public notebook layout with a compact guide index, installation steps, restrained controls and responsive editorial hierarchy.
- Explain chemistry, test planning and firing records as three ruled workflows; remove unverified outcome mockups and repeated feature cards.
- Replace the public homepage swatch mockup and stale test count with a reproducible recipe/UMF study, firing caveats and a clear installation action.
- Continuous integration runs on Blacksmith runners (#188, #189) and mirrors
  `master` to the Forgejo mirror (#190, #191).
- Dependencies updated, among them `cryptography` 50.0.2 (#167) and `Werkzeug`
  3.1.9 (#181).

### Fixed
- Predicted surface now follows the firing cone. The data loader dropped the
  cone table in `surface-prediction.json`, so every glaze was read against
  the cone-10 SiO2:Al2O3 lines (glossy from 5, satin from 4). Cone 3 and
  lower now use 4.0/3.0 and cone 4 to 6 use 4.5/3.5; cone 7 and up keep
  5.0/4.0. A low- or mid-fire glaze between the old and the new line reads
  one step glossier than before (a cone 6 glaze at SiO2:Al2O3 4.77 was
  satin, and is glossy now). The Stull lines are still the fallback when the
  data file has no cone table.
- Cone text is read one way everywhere — limits, surface thresholds, the web
  routes, the command line and the MCP server — through one reader,
  `core/chemistry/cones.py`. The zero series (cone 01 to 022) never reads a
  regular row. A cone without its own limits row is judged against a stand-in
  (the per-oxide midpoint of the rows bracketing it, or else the table's end
  row) and the result names the row it used. `confidence.limits` is computed
  from the numbers ("low" when an oxide is more than 20 % outside its range)
  instead of being parsed from the warning text (#194).
- The combination panel sends each glaze's firing cone with its surface
  request; a glaze without a cone sends none (#195).
- The MCP tool advertises `cone` as text or integer (text first), so a host
  keeps "04" as written instead of turning it into 4 (#196).
- Limits warnings name an oxide with no row in the limits table (lithium,
  strontium, lead) as not checked once it is above 0.05 of the fluxes, and the
  rating is at most medium while one is present. The warning names the row
  that stood in for a cone and says when the limits are a rough guide. Cone 10
  firing figures follow the Orton chart: 1282 °C / 2340 °F on the slow ramp
  and 1303 °C / 2377 °F on the fast ramp (#197).
- "All Glazes" was blank on a fresh install: the API's family keys are now
  mapped onto the keys the interface uses (#184).
- The public homepage again says that the GitHub Pages site is documentation
  and that the app is self-hosted (#181).
- Main-screen contrast now meets WCAG AA: the logo mark and active stage pill
  use a new `--terracotta-dark` accent token (5.15:1 as text on cream, 5.50:1
  under its white pill text), and sidebar section labels use the existing
  `--text-secondary` gray (4.99:1) instead of `--text-tertiary` (2.60:1).
- The main screen now passes the tastecheck page-wide a11y ship gate: badge
  and grade labels use AA-safe ink tones (`--celadon-ink`, `--amber-ink`,
  `--coral-ink`) on their 15% tints, the PWA install button uses
  `--terracotta-dark`, the stage-count chip on the active pill is legible, and
  a narrow-viewport rule keeps the header inside a 320px viewport. The gate's
  own contrast probe now reports 75 text pairs all at or above AA (worst
  4.58:1); the reflow320 and zoom400 probes no longer fail (the gate reports
  only a sticky-sidebar warning for them).
- Releasing a studio lab claim now returns the combination to the lab queue
  instead of hiding it.
- Experiments move to `in_progress` when advanced, so `/api/experiments/active`
  lists them; completed or failed experiments can no longer be advanced
  (which flipped failed ones to completed and rewrote `completed_at`).
- Confirming a combination through the firing log now marks it `documented`,
  matching the promote route; `/api/progress` counts documented combinations
  as tested.
- Docker Compose boots first-try on a fresh clone: `POSTGRES_PASSWORD` ships
  with a working dev default in `.env.example`, compose interpolations carry
  inline defaults, and `postgres` is `18-alpine` with the `postgres_data`
  volume mounted at `/var/lib/postgresql` (the postgres 18 image's own volume
  path) — the old `/var/lib/postgresql/data` mount crashed the 18 entrypoint
  (docker-library/postgres#37). Ory Kratos runs under v26.2.0: `serve` used the
  nonexistent `--watch-courier-templates` flag (now `--watch-courier`), `migrate
  sql` uses the explicit `up` subcommand, and `kratos/config.yml` gained the
  v26-required `secrets.cipher` key and the webhook auth `in: header` field
  while dropping the `enabled` keys the v26 schema rejects. The manual SQLite
  path is unchanged (#174).
- Keep public-site navigation visible on mobile; improve text/action contrast, keyboard focus and reduced-motion behavior.
- Point public website links and discovery metadata at the existing GitHub Pages site; the previously advertised custom domain does not resolve (#152, KLH-17).
- Remove the unpublished README URL from the public sitemap and distinguish self-hosted app examples from the public documentation site.

## [1.1.0] - 2026-04-27

### Added
- 44 community glazes across cone 6 and 10 (was 32 cone-10-only)
- Cone 6 oxidation glazes for electric kiln users (12 glazes)
- Cone 6 reduction glazes for gas kiln users (4 glazes)
- `cone` and `atmosphere` fields on every glaze entry
- Cone 5-6 layering combinations for the largest potter demographic
- SEO landing pages for calculator, UMF, CTE, and comparison queries
- AI discoverability files (llms.txt, llms-full.txt, ai.txt)
- GitHub Dependabot for automated dependency updates
- E2E smoke test scaffold with Playwright
- Launch contract tests for Docker, CI, and docs consistency
- SEO contract tests for sitemap, landing pages, and AI files
- nginx and nginx-tls reverse proxy configs for self-hosting
- requirements-dev.txt for development dependencies
- CITATION.cff for academic citation support
- ROADMAP.md for project direction visibility

### Changed
- Removed all studio-invented and commercial-product glazes to eliminate IP risk
- Replaced with safe traditional/published/ancient glazes (Song Dynasty, John Britt, etc.)
- Seed data and server templates updated from "studio" to "community" terminology
- Docker Compose uses env var substitution for secrets (no hardcoded passwords)
- CI upgraded: actions/checkout@v6, setup-python@v6, cache@v5, codecov@v6
- Dependencies updated to minimum floors in requirements.txt
- Test suite expanded from 111 to 139 tests
- Live site served from openglaze.kyanitelabs.tech
- `.env.example` cleaned up with proper sections and no default secrets

### Fixed
- Auth enforcement hardened with trusted proxy middleware
- Black and Ruff formatting consistency across codebase
- Duplicate and unused imports removed
- CONTRIBUTING.md port number corrected (8767 → 8768)
- Security headers (CSP, HSTS, X-Frame-Options) enforced
- DOMPurify XSS sanitization on the views that rendered through it (the glaze
  grid and the Kama chat). This did not cover the combination panel, the Studio
  board or the photo gallery; see Security under 1.2.0 (2026-11-29)
- SQLite WAL mode enabled for concurrent read/write safety

### Removed
- 7 studio-invented glazes (Clay on First / Default Studio IP)
- Studio-specific data (profile.json, clays.json, kilns.json) archived
- GITHUB_GUARDIAN_AUDIT.md (false-positive noise)
- HANDOFF.md (internal artifact, not user-facing)
- Clay on First / Default Studio references across all docs and code

## [1.0.0] - 2026-04-24

### Added
- Initial release of unified OpenGlaze
- Flask backend with REST API
- Vanilla JS frontend SPA
- SQLite/PostgreSQL dual database support
- Ory Kratos authentication integration
- Basic glaze CRUD operations
- Firing log tracking
- Photo documentation with gallery
- Recipe calculator with batch sizing
- Layering combination tracker
- User management and studio collaboration
- MIT license

[unreleased]: https://github.com/KyaniteLabs/openglaze/compare/v1.2.0...HEAD
[1.2.0]: https://github.com/KyaniteLabs/openglaze/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/KyaniteLabs/openglaze/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/KyaniteLabs/openglaze/releases/tag/v1.0.0
