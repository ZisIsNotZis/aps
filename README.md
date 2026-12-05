**English** | [简体中文](README.zh-CN.md)

<p align="center">
  <img src="aps-logo.svg" width="112" alt="APS logo">
</p>

<h1 align="center">APS · Advanced Planning &amp; Scheduling</h1>

<p align="center"><strong>Turn item flows, resources, rules, and orders into an executable production plan.</strong><br>
Model a factory in a typed JSON schema, compile it to constraints, solve it with interchangeable algorithms, and inspect the result on a Gantt chart — locally, in one workbench.</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-AGPL--3.0--only-blue.svg" alt="AGPL-3.0-only"></a>
  <a href="backend/cpu/pyproject.toml"><img src="https://img.shields.io/badge/Workbench%20Python-3.13-3776AB?logo=python&logoColor=white" alt="Workbench Python 3.13"></a>
  <a href="frontend/package.json"><img src="https://img.shields.io/badge/Vue%203%20%2B%20Vite-42b883?logo=vuedotjs&logoColor=white" alt="Vue 3 and Vite"></a>
  <a href="backend/tests"><img src="https://img.shields.io/badge/tests-Pytest%20%2B%20Playwright-45ba63" alt="Pytest and Playwright"></a>
</p>

> **Status: local prototype.** Start with the checked new-order example below. Existing scenarios and solver benchmarks are experimental, not acceptance of their business constraints.

## Quick start

Use interactive Bash with `setsid` on **x86-64 Linux**. Prepare **CPython 3.13.18**, **Node.js 24** with npm, and [uv](https://docs.astral.sh/uv/). The first-order setup below uses a separate CPU lock: no PyTorch, CUDA or Gurobi packages.

```bash
git clone https://github.com/ZisIsNotZis/aps.git
cd aps
(cd frontend && npm ci)
(cd backend/cpu && uv sync --locked --python 3.13.18 --no-python-downloads)
APS_PYTHON="$PWD/backend/cpu/.venv/bin/python" bash run.sh
```

**Already have `UV_DEFAULT_INDEX` set?** The CPU lock uses public PyPI. A different default index can make `uv sync --locked` report that the lockfile needs updating. If your network policy allows public PyPI, replace the CPU sync line above with this one (run it from the repo root):

```bash
(cd backend/cpu && env -u UV_DEFAULT_INDEX uv sync --locked --python 3.13.18 --no-python-downloads)
```

This unsets only `UV_DEFAULT_INDEX` for that command; other uv settings still apply. If your environment requires a managed index, keep that policy and ask your administrator for an approved CPU setup. Do not regenerate the lock to work around this error.

Open <http://127.0.0.1:5173>. In **Scenarios**, select **Whole batch: 0 opening blanks**, then **Load Scenario → Run Plan**. The default CP-SAT plan uses one machine: `cut` takes **0–6 min** and produces five blanks; `finish` uses those five blanks at minute 6 and takes **6–17 min**. **ORD-1** completes at **17 min**, with **0 min** lateness. The summary and last Gantt tick both read **17 min**.

![Same-machine cut and finish result, with a 17-minute order, summary and Gantt](docs/first-plan.png)

Press **Ctrl+C once in the launch terminal** to close both services. The API health endpoint is <http://127.0.0.1:8000/api/health>. `bash run.sh -b` or `bash run.sh -f` runs only one side. Use distinct `BACKEND_PORT` and `FRONTEND_PORT` if the defaults are occupied. See the [tested install environment, Python 3.15 limitation, and experimental solver setup](docs/first-plan.md#installation-and-locks).

## What it can do now

- **Unified Planner UI** — load a scenario, inspect and edit entities, rules, and orders, run a plan, and read the resulting Gantt chart in the browser.
- **Typed planning model** — entities, selectors, transformation rules, orders, holding rules, deadlines, release times, and money-based objectives, validated with Pydantic.
- **Compiler and evaluator** — validates the model, compiles restricted `$` expressions, simulates inventory and resource effects, and scores the result.
- **Swappable solvers** — list scheduling, OR-Tools CP-SAT, and a fluid/proportional-fairness simulator in-tree, plus optional Gurobi and Timefold plugins behind the same interface.
- **One checked new-order example and nine legacy scenario templates** — discrete manufacturing, electronics SMT, job shop, assembly line, automotive stamping, furniture, food processing, pharma, and semiconductor.
- **Small HTTP API** — `GET /api/health`, `GET /api/unified/scenarios`, `GET /api/unified/scenarios/{id}`, `POST /api/unified/plan`, and `POST /api/unified/validate`.

### Solvers at a glance

| Solver | Approach | Notes |
|---|---|---|
| `greedy` | Interleaved BOM-order list scheduling | Fastest baseline; usually more blocks |
| `cp_sat` | OR-Tools CP-SAT | Default; strongest money objective on most recorded scenarios |
| `fluid` | Proportional fairness + ASAP simulation | Feasibility-oriented; competitive money |
| `gurobi` | Mixed-integer programming | Optional; needs a Gurobi license |
| `timefold` | Java sidecar | Experimental; needs Java 21+ and a built JAR |

On the project's recorded scenario suite, `greedy`, `cp_sat`, and `fluid` each fulfilled all orders (9/9). Average solve times were roughly **1s**, **20s**, and **14s** respectively on that benchmark setup. These are project-specific experiments, not general guarantees — see [`docs/benchmark-results.md`](docs/benchmark-results.md) and [`backend/aps/unified/solvers/README.md`](backend/aps/unified/solvers/README.md).

### Known limits

- Historical rescheduling is not supported: do not submit completed operations, locked operations, or a freeze fence. The legacy API can ignore these fields.
- The default API rejects known unsupported per-unit make/consume chains instead of returning an apparently fulfilled plan. Other legacy paths are unverified and may not give meaningful order completion. See the [first-plan scope](docs/first-plan.md#scope).
- Both development servers are local-only by default.
- Gurobi needs a valid installation and license. Timefold needs Java 21+, Maven, and its built JAR. Both are optional.
- Solver output can be heuristic or time-limited. Validate schedules against real capacity, calendars, quality, safety, and business constraints before acting on them.
- `docs/archive/` contains earlier design notes; [`docs/unified-aps-model.md`](docs/unified-aps-model.md) is the canonical model specification.

## Architecture

The workbench is two processes: a Vue 3 SPA that owns modelling and visualisation, and a FastAPI backend that owns the model contract, the compiler, the solver plugins, and the evaluator. They talk over a small JSON API — the UI never imports planning logic, so a solver can be swapped or benchmarked headlessly from Python.

```text
aps/
├── backend/
│   ├── main.py                  # uvicorn entry point (exports aps.api:app)
│   ├── aps/unified/             # _schema · _compile · _expr · _evaluate · _solve
│   │   ├── solvers/             # greedy · cp_sat · fluid · gurobi · timefold
│   │   └── scenarios/           # built-in scenario generators + registry
│   ├── tests/                   # pytest suite (model, compile, solve, API)
│   └── benchmark_*.py           # solver benchmark drivers and recorded JSON
├── frontend/
│   ├── src/components/UnifiedPlanner.vue   # scenario picker, model editor, results, Gantt
│   ├── src/App.vue
│   └── tests/                   # Playwright specs
├── docs/                        # model spec, design index, benchmark records, archive
├── run.sh                       # starts both dev servers
└── aps-logo.svg
```

```mermaid
flowchart LR
  UI["Vue 3 + Vite<br/>Unified Planner + Gantt"] -->|"REST / JSON"| API["FastAPI<br/>health · scenarios · plan · validate"]
  API --> MODEL["Typed model<br/>Pydantic schema"]
  MODEL --> COMPILER["Compiler<br/>selectors + $ expressions"]
  COMPILER --> SOLVERS["Solver registry<br/>greedy · CP-SAT · fluid · Gurobi · Timefold"]
  SOLVERS --> EVAL["Evaluator<br/>inventory · resources · money"]
  EVAL --> API
  SCENARIOS["Built-in scenario generators"] --> MODEL
```

- `frontend/` — Vue 3 + Vite workbench; `UnifiedPlanner.vue` owns the scenario, model, result, and Gantt views.
- `backend/aps/unified/_schema.py` — the `PlanningModel` contract; `_compile.py` turns it into a timed plan, `_expr.py` implements the restricted expression DSL, and `_evaluate.py` scores schedules.
- `backend/aps/unified/_solve.py` + `solvers/` — solver registration and dispatch; every plugin implements `solve(CompiledPlan, SolverConfig) -> SolverResult`.
- `backend/aps/unified/scenarios/` — one generator per scenario plus the registry that lists them.
- `docs/` — canonical model spec ([`unified-aps-model.md`](docs/unified-aps-model.md)), [design-doc index](docs/design-doc-index.md), benchmark records, and archived notes.
- `run.sh` — starts the backend (Uvicorn) and frontend (Vite) together on loopback.

## How to develop

Backend development checks use the separate full solver project below, not the CPU quick-start environment. See [installation and locks](docs/first-plan.md#installation-and-locks).

```bash
cd backend
uv sync
uv run --with pytest --with httpx pytest   # pytest/httpx are test-only, not project deps
uv run --with ruff ruff check .             # lint config lives in pyproject.toml
```

Frontend build and tests:

```bash
cd frontend
npm ci
npm run build
npx playwright install                      # first run only: fetch browser binaries
npm run dev -- --port 5174 &                # Playwright expects http://127.0.0.1:5174
npx playwright test                         # specs live in frontend/tests
```

To extend the project:

- Add a scenario under `backend/aps/unified/scenarios/` and register it in `registry.py`.
- Add a solver under `backend/aps/unified/solvers/`, register it with `@register_solver("name")`, and import it from `_solve.py`.
- Rerun `backend/benchmark_solvers.py` or `backend/benchmark_scale.py` when solver behavior changes; record results beside the existing benchmark docs.

## How to contribute

Issues and focused pull requests are welcome. For solver changes, include a small reproducible model and report the effect on objective, makespan, and block count; update tests when behavior changes. Read [`CONTRIBUTING.md`](CONTRIBUTING.md), [`SECURITY.md`](SECURITY.md), and [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md) before opening a change.

Agents are welcome to triage issues, reproduce failures, add tests, and update docs. Maintainers review and merge contributions.

## Roadmap

### Implemented

- Unified typed model covering entities, selectors, rules, orders, holding rules, deadlines, release times, and money objectives.
- Compiler, evaluator, and restricted `$` expression DSL with validation.
- Greedy, CP-SAT, and fluid solvers in-tree; optional Gurobi and Timefold plugins.
- Nine registered manufacturing scenarios with a browser scenario picker.
- Unified Planner UI with model inspection, plan execution, and an SVG Gantt chart.
- Health, scenario, plan, and validate HTTP endpoints.
- Backend unit tests and Playwright frontend specs; recorded solver benchmark reports.

### Planned

- Stabilize the model/schema and error messages.
- Make solver selection and time limits explicit in the UI/API.
- Expand correctness and performance benchmarks with reproducible hardware and configuration.
- Improve persistence, import/export, and scenario authoring.
- Harden authentication, deployment, and operational observability before any network-facing use.
- Complete Timefold material-flow constraints and reward calibration; a commercial Gurobi license would unlock larger models.

### Future vision

APS could become a transparent planning laboratory or an embeddable scheduling service for teams that want to inspect and tailor the optimization layer. That depends on stronger validation, explainability, and production hardening — not on adding more surface area for its own sake.

## Versioning

The backend package is `0.1.0`; the frontend is an internal `0.0.0` app. Release notes live in Git history. See [`docs/project-status.md`](docs/project-status.md) for scope and evidence.

## License

APS is available under the [GNU Affero General Public License v3.0-only](LICENSE).
