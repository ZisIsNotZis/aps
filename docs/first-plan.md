# First plan: whole batch with zero opening blanks

The [README](../README.md#quick-start) leads through the ordinary scenario picker, without importing a model or editing a request. The [synthetic model generator](../backend/aps/unified/scenarios/_whole_batch.py) orders the rules `finish`, then `cut` in its input on purpose. The result should be displayed in start-time order, not input order.

| Time from start | Operation | Inventory event |
|---|---|---|
| 0 min | `cut` starts | consumes 5 units of steel |
| 6 min | `cut` ends, `finish` starts | makes 5 blanks, then consumes those 5 |
| 17 min | `finish` ends | makes 5 components; `ORD-1` completes before its 20-minute deadline |

Both operations use the same machine, with no overlap. The workbench screenshot in the README is from the pre-publication browser check of this synthetic example (not a mockup). The API returns an optimal CP-SAT result with `makespan_s: 1020`, order `completion_tick: 17`, and `lateness_ticks: 0`. Ticks are one minute on this API path. The solver runtime shown in the UI is not part of the schedule.

## Installation and locks

The README installs into `backend/cpu/.venv`, independently of `backend/.venv`. The [CPU manifest](../backend/cpu/pyproject.toml) and [lock](../backend/cpu/uv.lock) target CPython 3.13 on x86-64 Linux. The tested combination is **CPython 3.13.18, uv 0.13.9, Node.js 24.22.3 and npm 12.2.3 on x86-64 Ubuntu (27.04 development userspace, glibc 2.44) under WSL 2**. The Python and Node tooling were already available; the package installs used initial empty uv/npm caches, a new virtual environment, and no `node_modules`. The backend installed 21 locked distributions from public PyPI, with CP-SAT and no PyTorch, CUDA or Gurobi. `npm ci` uses the unchanged frontend lock (tarballs from `registry.npmmirror.com`). Under WSL, use Node and npm installed inside Linux; a Windows `npm` on the WSL `PATH` may report a successful `npm ci` but install Windows native bindings that Linux Vite cannot load. Check `command -v node npm` if needed. Other Python versions and platforms are not covered by this check.

### If uv says the CPU lockfile needs updating

The CPU lock records public PyPI as its package source (`pypi.org`, with distributions on `files.pythonhosted.org`). A conflicting `UV_DEFAULT_INDEX` can cause this error even with the tested Python and uv versions. If public PyPI access is allowed, retry from the repository root with:

```bash
(cd backend/cpu && env -u UV_DEFAULT_INDEX uv sync --locked --python 3.13.18 --no-python-downloads)
```

This changes only that process's `UV_DEFAULT_INDEX`. It does not ignore uv configuration files, other index settings, or offline mode, and it does not change the lock. If the command still fails, check for other index overrides. If a managed index is required, ask your administrator for an approved CPU setup rather than removing the policy or regenerating the lock.

### Full experimental environment

The original `backend/pyproject.toml` and `backend/uv.lock` are unchanged. Running `uv sync --locked` directly in `backend` selects that full experimental environment (Tsinghua PyPI mirror), including PyTorch and Gurobi; on Linux it can pull in CUDA packages. **Do not use Python 3.15 for either setup.** The CPU profile requires 3.13; the full lock rejected CPython 3.15.2 because `gurobipy==13.0.2` has no matching wheel. The full solver setup and licensing are not part of the first-order check.

## Using compatible preprovisioned dependencies

Skip the installation commands only when you already have a compatible Linux/WSL environment with the backend Python environment and frontend dependencies from these locks. Set `APS_RUNTIME` to the path of that provisioning tree. From a fresh clone:

```bash
: "${APS_RUNTIME:?Set APS_RUNTIME to the compatible preprovisioned tree}"
cmp backend/uv.lock "$APS_RUNTIME/backend/uv.lock" &&
  cmp frontend/package-lock.json "$APS_RUNTIME/frontend/package-lock.json" &&
  ln -s "$APS_RUNTIME/frontend/node_modules" frontend/node_modules &&
  APS_PYTHON="$APS_RUNTIME/backend/.venv/bin/python" bash run.sh
```

Lock-file equality alone does not establish which dependencies are installed. The scoped WSL setup uses the already available FastAPI 0.139.0, Pydantic 2.13.4, Uvicorn 0.51.0, OR-Tools 9.15.6755, Vue 3.5.38 and Vite 8.1.0. PyTorch is declared in the backend lock but not installed in this setup; the ordinary CP-SAT path does not import it. This was the separate browser and shutdown check, not the empty-cache CPU installation check described above.

## Scope

- The checked path is a **new** order in the built-in synthetic scenario: two fixed lots on one unchanged machine, material selected only by literal type with a unit coefficient, and a single terminal order without opening finished goods, release time, expiry, or holding rules. It does not establish scheduling correctness for arbitrary input within or outside those shapes.
- The default HTTP planner rejects potentially overlapping per-unit material flows outside its recognized two-step fixed-batch case. For example, change `cut`'s minimum batch from 5 to 4 (holding the maximum at 5). `Run Plan` should report an unsupported material flow rather than show the preceding order and Gantt as a new result. The plan endpoint returns 422; the validation endpoint returns `valid: false`. This is not comprehensive model verification.
- Legacy templates and alternate solvers are experimental. The material guard can reject some older templates; a successful legacy request is not proof of inventory timing or order completion. No representative historical reschedule, completed work, locked operation, freeze fence, production input, or complex template is supported by this check. The legacy API can ignore history fields; do not submit them.
