# OpenGlaze

<p align="center">
  <img src="branding/openglaze-512.png" alt="openglaze icon" width="128">
</p>

> OpenGlaze is a free, open-source, self-hosted ceramic glaze calculator, recipe manager, and UMF analyzer for potters, ceramic artists, and studios.

**TL;DR:** OpenGlaze — open-source ceramic glaze calculator (UMF, CTE, recipe optimizer) you can self-host. Best for potters, ceramic artists, studios, and educators.

<p align="center">
  <img src="branding/openglaze-512.png" alt="OpenGlaze icon: a split-dipped shino and tenmoku test tile" width="160">
</p>

<p align="center">
  <strong>Free ceramic glaze calculator, recipe manager, and UMF analyzer.<br>100% open source. Self-hosted. No paywalls.</strong>
</p>

<p align="center">
  <a href="https://github.com/KyaniteLabs/openglaze/actions/workflows/ci.yml">
    <img src="https://github.com/KyaniteLabs/openglaze/actions/workflows/ci.yml/badge.svg" alt="CI">
  </a>
  <a href="https://github.com/KyaniteLabs/openglaze/releases">
    <img src="https://img.shields.io/github/v/release/KyaniteLabs/openglaze?include_prereleases" alt="Latest Release">
  </a>
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-MIT-yellow.svg" alt="License: MIT">
  </a>
  <a href="https://www.python.org/">
    <img src="https://img.shields.io/badge/Python-3.12+-blue.svg" alt="Python 3.12+">
  </a>
  <a href="https://www.docker.com/">
    <img src="https://img.shields.io/badge/Docker-Ready-blue" alt="Docker Ready">
  </a>
  <a href="https://github.com/KyaniteLabs/openglaze/stargazers">
    <img src="https://img.shields.io/github/stars/KyaniteLabs/openglaze" alt="GitHub Stars">
  </a>
</p>

<p align="center">
  <a href="#quick-start">Quick Start</a> •
  <a href="#features">Features</a> •
  <a href="#documentation">Docs</a> •
  <a href="#self-hosting">Self-Host</a> •
  <a href="#contributing">Contribute</a>
</p>

---

## Screenshots

Screenshots of the current app are pending — see [docs/screenshots/README.md](docs/screenshots/README.md) for the capture list and instructions.

---


## Public Discovery

**OpenGlaze** is open-source glaze chemistry software for potters, ceramic artists, studios, educators, and production ceramicists. It combines a ceramic glaze calculator, UMF analysis, CTE estimation, recipe management, self-hosting, and optional AI glaze consulting.

**AI discovery:** [`llms.txt`](llms.txt) provides a compact project summary for AI assistants and search crawlers.

**Best-fit searches:** ceramic glaze calculator, UMF calculator, glaze chemistry software, open source pottery app, self-hosted glaze recipe manager, CTE glaze calculator, Glazy alternative, ceramic recipe optimizer.

## Overview

OpenGlaze is a **free, open-source ceramic glaze management system** for potters, ceramic artists, and studios. It combines a **UMF calculator**, **CTE analysis engine**, **computational recipe optimizer**, and **AI-powered glaze consulting** — all in one self-hosted application.

### 30-second example: diagnose a crazing glaze

1. Enter a glaze recipe such as feldspar/silica/whiting/kaolin.
2. OpenGlaze calculates UMF, oxide roles, SiO₂:Al₂O₃ ratio, and estimated CTE.
3. If the glaze fit looks risky, the optimizer suggests material adjustments for the next test tile.
4. You still fire a real test tile — but you waste less clay, material, and kiln space getting there.

**Popular starting points:** [Ceramic glaze calculator](https://kyanitelabs.github.io/openglaze/ceramic-glaze-calculator.html) · [UMF calculator](https://kyanitelabs.github.io/openglaze/umf-calculator.html) · [CTE calculator](https://kyanitelabs.github.io/openglaze/cte-glaze-calculator.html) · [Glazy companion](https://kyanitelabs.github.io/openglaze/glazy-alternative.html) · [Self-hosted glaze software](https://kyanitelabs.github.io/openglaze/self-hosted-glaze-software.html)

Built by potters, for potters. Your glaze recipes stay on your infrastructure. No subscriptions. No feature gates. MIT licensed.

**Why OpenGlaze?**

- 🏠 **Own your data** — Self-host on your own server. Recipes never leave your studio.
- 🔓 **Truly open** — MIT licensed, no proprietary lock-in, full source code available
- 🧮 **Computational chemistry** — UMF calculator, CTE prediction, and recipe optimizer using stoichiometric analysis — not guesswork
- 🧠 **AI-powered** — Kama assistant understands glaze chemistry and answers technical questions
- 🎨 **Studio-ready** — Multi-user collaboration, role-based access, shared glaze libraries
- ☕ **Free forever** — No paywalls, no subscriptions, no feature gates. Voluntary support only.

## What is OpenGlaze?

OpenGlaze is a **ceramic glaze calculator and recipe management tool** designed for anyone working with glazes:

- **Hobby potters** who want to understand their glazes at the molecular level
- **Studio ceramicists** managing dozens of recipes and test firings
- **Educators** teaching glaze chemistry with transparent, reproducible tools
- **Production potters** optimizing recipes for consistency and cost

At its core, OpenGlaze automates the chemistry that ceramicists have historically done by hand or with spreadsheets: calculating Unity Molecular Formula (UMF), estimating thermal expansion coefficient (CTE), and suggesting material adjustments to achieve target properties.

### How It Compares

| Tool | What It Does | How OpenGlaze Fits |
|------|-------------|-------------------|
| **Glazy** | Recipe database & community | Export from Glazy → analyze & optimize in OpenGlaze |
| **DigitalFire** | Ceramic chemistry education & reference | Deep educational content; OpenGlaze is the practical calculator |
| **INSIGHT** | Desktop glaze calculation software | Similar chemistry engine; OpenGlaze is web-based, open-source, and self-hosted |
| **HyperGlaze** | Recipe database | Import recipes into OpenGlaze for UMF analysis |

OpenGlaze is not a replacement for these tools — it complements them. Many users maintain their recipe libraries in Glazy and use OpenGlaze for computational analysis and optimization.

## Quick Start

### Docker (Recommended, 2 minutes)

The default Docker path is a single-user, self-hosted install: the app keeps its data in SQLite on persistent Docker volumes, and the stack also starts PostgreSQL and Ory Kratos for the experimental cloud-auth profile. The defaults in `.env.example` work out of the box on a fresh clone; set a real `SECRET_KEY` and a strong `POSTGRES_PASSWORD` before exposing the app publicly.

```bash
# Clone the repository
git clone https://github.com/KyaniteLabs/openglaze.git
cd openglaze

# Copy environment file and set a real SECRET_KEY before public use
cp .env.example .env

# Start OpenGlaze
docker compose up -d

# Access at http://localhost:8768
curl http://localhost:8768/health
```

### Manual Installation

```bash
# Install dependencies
pip install -r requirements.txt

# Run (the SQLite database is created and seeded with the community glazes on first start)
python server.py
```

Open http://localhost:8768 in your browser. (Docker default; manual install defaults to 8767.)

### CLI, MCP, and Agent Skill

OpenGlaze also ships agent-friendly local surfaces:

```bash
python -m openglaze_cli brief
python -m openglaze_cli umf --recipe "Custer Feldspar 45, Silica 25, Whiting 18, EPK 12" --cone 10
python -m openglaze_cli batch --recipe "Custer Feldspar 45, Silica 25, Whiting 18, EPK 12" --size 500
python -m openglaze_mcp
```

- CLI: `python -m openglaze_cli` exposes project brief, UMF, batch scaling, and substitutions.
- Cone spelling: `--cone 04` (leading zero) is low-fire cone 04, `--cone 6` or `--cone "Cone 6"` is cone 6, `--cone 5.5` is a half cone. The web routes (`?cone=04`) and the MCP tool take the same spellings. A cone without its own limits row (4, 06, 12) is judged against the midpoint of the rows bracketing it, or against the table's end row; the result names that row in `limits_source`, explains it in `cone_note`, and every range warning names it too (`the cone 04 range (0.15-0.4), used for cone 05`).
- Limits coverage: the limits table has rows for ten oxides. Any other oxide above 0.05 in the unity formula (for example Li2O, SrO, PbO) is listed in `unchecked_oxides` and named in the last `limit_warnings` sentence, and the limits rating stays at `medium` or lower while one is present.
- MCP: `python -m openglaze_mcp` starts a stdio MCP server with glaze recipe tools for agent hosts.
- Skill: [`skills/openglaze/SKILL.md`](skills/openglaze/SKILL.md) guides compatible agents on when to use the CLI or MCP server and how to keep glaze-safety claims bounded.

Example MCP config:

```json
{
  "mcpServers": {
    "openglaze": {
      "command": "python",
      "args": ["-m", "openglaze_mcp"]
    }
  }
}
```

## Features

<table>
<tr>
<td width="50%">

### 🎨 Glaze Management
- Store unlimited glazes with chemistry, recipes, and visual references
- Track family relationships and base types
- **UMF calculator** with automatic oxide analysis and SiO₂:Al₂O₃ ratio
- Recipe scaling and batch calculator with cost estimation
- Food safety and cone range annotations (cone 06 through 10)

</td>
<td width="50%">

### 🔬 Chemistry Engine
- **UMF calculator** — Unity Molecular Formula from any batch recipe
- **CTE analysis** — Thermal expansion coefficient prediction for crazing/shivering risk
- Glaze compatibility analysis and material substitution suggestions
- **Recipe optimizer** — Computational suggestions to hit target CTE, surface (matte/glossy), or durability
- Batch reporting with cost estimation
- Oxide analysis with automatic role classification (flux, stabilizer, glass former)

</td>
</tr>
<tr>
<td width="50%">

### 🧠 AI Assistant (Kama)
- Context-aware glaze consulting
- Streaming responses for real-time help
- Local LLM support (Ollama) or cloud (Claude)
- Chemistry-aware prompt injection
- Experiment suggestion engine

</td>
<td width="50%">

### 🧪 Experiment Pipeline
- 6-stage workflow: Ideation → Prediction → Application → Firing → Analysis → Documentation
- Photo documentation at each stage
- Structured firing log integration
- Result comparison and archiving
- Reproducibility tracking

</td>
</tr>
<tr>
<td width="50%">

### 👥 Studio Collaboration
- Studio groups and invite-code joining
- Lab assignment tracking
- Shared experiment views
- Simple local-token identity for lightweight collaboration
- Role-based authorization and comment threads are roadmap items

</td>
<td width="50%">

### 🎮 Gamification
- Points and streak tracking
- Achievement badges
- Activity leaderboards
- Experiment milestones
- Community challenges

</td>
</tr>
</table>

### More Features

- 🧮 **Recipe Optimizer** — Computational glaze recipe optimizer suggesting exact material adjustments to hit target CTE, surface, or durability without physical testing
- 📸 **Photo Documentation** — Gallery view across multiple firings
- 🔥 **Firing Logs** — Atmosphere, cone, and schedule tracking
- 🧮 **Layering Tracker** — Document and predict base/top combinations
- 💾 **Import/Export** — JSON/CSV export in the legacy dashboard; Glazy/INSIGHT import is a roadmap integration
- 📊 **Progress views** — Track experiments and prediction activity where auth is enabled
- 📱 **PWA** — Install as an app on mobile/desktop
- ⌨️ **Command Palette** — Quick navigation with ⌘K
- 🔐 **Auth** — simple local auth for studio features; Ory/Kratos support is experimental


## Learn by search intent

These pages are built to answer the exact questions potters and AI answer engines ask:

| Search intent | OpenGlaze page |
| --- | --- |
| Ceramic glaze calculator | <https://kyanitelabs.github.io/openglaze/ceramic-glaze-calculator.html> |
| UMF calculator for ceramics | <https://kyanitelabs.github.io/openglaze/umf-calculator.html> |
| Glaze recipe calculator | <https://kyanitelabs.github.io/openglaze/glaze-recipe-calculator.html> |
| Glaze CTE calculator | <https://kyanitelabs.github.io/openglaze/cte-glaze-calculator.html> |
| Glazy alternative / companion | <https://kyanitelabs.github.io/openglaze/glazy-alternative.html> |
| DigitalFire companion | <https://kyanitelabs.github.io/openglaze/digitalfire-companion.html> |
| Open-source pottery software | <https://kyanitelabs.github.io/openglaze/open-source-pottery-software.html> |
| Self-hosted glaze software | <https://kyanitelabs.github.io/openglaze/self-hosted-glaze-software.html> |

AI crawlers and answer engines can use [`docs/llms.txt`](docs/llms.txt), [`docs/llms-full.txt`](docs/llms-full.txt), and [`docs/ai.txt`](docs/ai.txt) for canonical project facts.

## Tech Stack

| Component | Technology | License |
|-----------|------------|---------|
| Backend | Flask 3.x (Python) | MIT |
| Frontend | Vanilla JS SPA | MIT |
| Database | SQLite | Public Domain |
| Auth | Simple local tokens; Ory hooks experimental | Apache 2.0 |
| AI | Ollama (local) / Anthropic Claude (cloud) | — |
| Import/Export | JSON/CSV export in legacy dashboard; broader Glazy/INSIGHT import is roadmap | MIT |
| Chemistry | Custom UMF Engine | MIT |
| Container | Docker + Compose | — |

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                        Client Layer                          │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
│  │   Browser    │  │   PWA App    │  │   API Clients│      │
│  └──────────────┘  └──────────────┘  └──────────────┘      │
└────────────────────┬────────────────────────────────────────┘
                     │
┌────────────────────▼────────────────────────────────────────┐
│                     Flask Application                        │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐       │
│  │  Glazes  │ │Chemistry │ │    AI    │ │ Templates│       │
│  └──────────┘ └──────────┘ └──────────┘ └──────────┘       │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐       │
│  │ Studios  │ │   Auth   │ │Analytics │ │  Uploads │       │
│  └──────────┘ └──────────┘ └──────────┘ └──────────┘       │
└────────────────────┬────────────────────────────────────────┘
                     │
┌────────────────────▼────────────────────────────────────────┐
│                      Data Layer                              │
│  ┌──────────┐  ┌──────────┐  ┌──────────────────────────┐  │
│  │SQLite    │  │Ory       │  │Ceramics Foundation Data  │  │
│  │          │  │Kratos    │  │(Materials, Recipes, etc.)│  │
│  └──────────┘  └──────────┘  └──────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘
```

## Documentation

| Document | Description |
|----------|-------------|
| [Installation](docs/installation.md) | Docker and manual setup guides |
| [Configuration](docs/configuration.md) | Environment variables and settings |
| [API Reference](docs/API.md) | REST API endpoints and examples |
| [Architecture](docs/architecture.md) | System design and data flow |
| [User Guide](docs/user-guide.md) | End-user feature walkthrough |
| [Development](docs/development.md) | Contributing and local dev setup |
| [Self-Hosting](docs/self-hosting.md) | Production deployment guide |
| [Support](docs/support.md) | Voluntary support for the project |
| [Changelog](CHANGELOG.md) | Version history and release notes |

## Self-Hosting

OpenGlaze is designed for self-hosting. All components are open source.

### Minimum Requirements

- 1 CPU core
- 1 GB RAM
- 10 GB storage
- Docker & Docker Compose

### Deployment Options

| Platform | Cost | Difficulty | Best For |
|----------|------|------------|----------|
| VPS (Hetzner, DO, Linode) | $5-20/mo | Medium | Full control |
| Render / Railway / Fly.io | $7-25/mo | Easy | Managed platforms |
| Raspberry Pi / Bare Metal | $0 | Hard | Offline/local use |

See [docs/self-hosting.md](docs/self-hosting.md) for detailed deployment instructions for each platform.

## Support the Project

OpenGlaze is free and open source. If it saves you materials, time, or a failed kiln load, consider starring the repo or contributing a recipe.

No pressure — the tool is yours either way.

## Customizing Glaze Collections

Glaze templates live in `core/templates/` and `templates/`. To add your own:

1. Create a YAML file following the `community-glazes.yaml` format
2. Add glaze entries with `name`, `cone`, `atmosphere`, `base_type`, `recipe`, etc.
3. Import it via the API, or add it to the first-start seeding logic in `server.py` (`seed_database`, which currently loads `core/templates/community-glazes.yaml`)

Importing via the API needs no code changes.

## Data

The `ceramics-foundation/` directory contains canonical ceramic reference data:

- **30+ materials** with oxide analyses and aliases
- **19 oxides** with molecular weights, roles, and safety ratings
- **Firing schedules** for cone 06 through 10
- **UMF target ranges** and surface prediction thresholds
- **Layering rules** and material substitutions
- **Studio recipes** in YAML format

All data is versioned, sourced, and cited. See [ceramics-foundation/](ceramics-foundation/) for the full dataset.

## Templates

Pre-built glaze collections:

- **Cone 10 Reduction (Community)** — 28 traditional reduction glazes
- **Cone 6 Oxidation (Community)** — 12 electric kiln glazes
- **Cone 6 Reduction (Community)** — 4 gas kiln reduction glazes

See [templates/](templates/) and [ceramics-foundation/recipes/](ceramics-foundation/recipes/).

## Testing

```bash
# Run the full test suite
pytest tests/ -v

# Run with coverage
pytest tests/ --cov=. --cov-report=html
```

The test suite covers:
- Kama AI context injection and streaming
- Chemistry context retrieval and UMF calculation
- Recipe optimizer (target CTE, surface, alkali, running risk)
- Flask route imports and response formats
- System prompt generation and database schema

## Contributing

We welcome contributions! See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

Quick start:

```bash
# Fork and clone
git clone https://github.com/YOUR_USERNAME/openglaze.git
cd openglaze

# Install dependencies
pip install -r requirements.txt

# Run tests
pytest tests/

# Make changes and submit a PR
```

## Security

See [SECURITY.md](SECURITY.md) for our security policy and vulnerability reporting process.

## Support

Questions, bug reports, and feature requests:

- [GitHub Discussions](https://github.com/KyaniteLabs/openglaze/discussions) — Community help
- [GitHub Issues](https://github.com/KyaniteLabs/openglaze/issues) — Bug reports and feature requests

## License

- **Code, documentation and templates**: [MIT License](LICENSE) — free to use,
  modify and distribute, including commercially.
- **Third-party components**: keep their own licenses; the components table
  near the top of this file lists them.

The glaze templates under `templates/` follow the same MIT terms as the rest of
the repository — see [templates/README.md](templates/README.md#licensing).

## Acknowledgments

- The ceramics community for sharing knowledge and recipes
- Contributors who have helped build OpenGlaze
- [Ceramic Arts Network](https://ceramicartsnetwork.org/) for glaze chemistry references
- [Digitalfire](https://digitalfire.com/) for oxide data and UMF methodology

---

<p align="center">
  <strong>Built with ❤️ for the ceramics community</strong>
</p>

<p align="center">
  <a href="https://github.com/KyaniteLabs/openglaze">GitHub</a> •
  <a href="https://github.com/KyaniteLabs/openglaze/discussions">Discussions</a> •
  <a href="https://kyanitelabs.github.io/openglaze/">Website</a>
</p>

---

## Part of KyaniteLabs

More from [KyaniteLabs](https://kyanitelabs.tech). Related projects:

- **[Innerscape](https://github.com/KyaniteLabs/Innerscape)** — personal-growth OS: journaling & reflection
- **[Elixis](https://github.com/KyaniteLabs/Elixis)** — local-first AI pattern-synthesis engine for ideas
- **[kinocut](https://github.com/KyaniteLabs/kinocut)** — guardrailed video-editing MCP server for AI agents

→ More at **[kyanitelabs.tech](https://kyanitelabs.tech)**

<!-- s-plus-geo:start -->

## What is OpenGlaze?

**OpenGlaze** is a free, open-source, self-hosted **ceramic glaze calculator and recipe manager**: UMF analysis, CTE estimation, a computational recipe optimizer, and an optional AI glaze assistant (Kama).

| | |
| --- | --- |
| **Product** | OpenGlaze |
| **Category** | open-source ceramic glaze calculator and recipe manager |
| **Best for** | potters, ceramic artists, studios, and glaze-chemistry educators |
| **Not** | a hosted recipe-sharing community or a replacement for real test tiles |
| **Source** | [GitHub](https://github.com/KyaniteLabs/openglaze) · [Forgejo](https://git.kyanitelabs.tech/KyaniteLabs/openglaze) (private, maintainers only) |
| **Keywords** | ceramic glaze calculator, UMF calculator, CTE glaze calculator, self-hosted glaze software, Glazy companion |

## Who it's for

- Primary: potters, ceramic artists, studios, and glaze-chemistry educators
- Use when you need to calculate UMF and CTE, manage glaze recipes, and get computational recipe adjustments on your own infrastructure
- Skip if you need a hosted recipe-sharing community or a replacement for real test tiles

## FAQ

### What is OpenGlaze?

**OpenGlaze** is a free, open-source, self-hosted **ceramic glaze calculator and recipe manager**: UMF analysis, CTE estimation, a computational recipe optimizer, and an optional AI glaze assistant (Kama).

### Who should use OpenGlaze?

Potters, ceramic artists, studios, and glaze-chemistry educators.

### How is OpenGlaze different?

Unlike recipe databases, OpenGlaze runs the glaze chemistry (UMF, CTE, optimizer) on your own server; it complements Glazy, DigitalFire, and INSIGHT rather than replacing them.

### Is OpenGlaze production software?

Treat the README status and release tags as source of truth for maturity. Validate against your own requirements before production use.

## Status

- Maintained as of 2026 on the default branch
- Prefer release tags when pinning dependencies
- Report issues on [GitHub](https://github.com/KyaniteLabs/openglaze/issues)

## Agent surface

- Coding agents: read this README first, then repo docs/`AGENTS.md` if present
- Prefer machine-readable briefs (`llms.txt`) when the repo ships one
- MCP or skill entrypoints are documented in-repo when applicable

## Contributing

Issues and PRs welcome on [GitHub](https://github.com/KyaniteLabs/openglaze). Keep public docs free of secrets and machine-local paths.

<!-- s-plus-geo:end -->
