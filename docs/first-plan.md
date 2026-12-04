# First plan: whole batch with zero opening blanks

The [README](../README.md#quick-start) leads through the ordinary scenario picker, without importing a model or editing a request. The [synthetic model generator](../backend/aps/unified/scenarios/_whole_batch.py) orders the rules `finish`, then `cut` in its input on purpose. The result should be displayed in start-time order, not input order.

| Time from start | Operation | Inventory event |
|---|---|---|
| 0 min | `cut` starts | consumes 5 units of steel |
| 6 min | `cut` ends, `finish` starts | makes 5 blanks, then consumes those 5 |
| 17 min | `finish` ends | makes 5 components; `ORD-1` completes before its 20-minute deadline |

Both operations use the same machine, with no overlap. The workbench screenshot in the README is from the pre-publication browser check of this synthetic example (not a mockup). The API returns an optimal CP-SAT result with `makespan_s: 1020`, order `completion_tick: 17`, and `lateness_ticks: 0`. Ticks are one minute on this API path. The solver runtime shown in the UI is not part of the schedule.

## Using compatible preprovisioned dependencies

Skip the installation commands only when you already have a compatible Linux/WSL environment with the backend Python environment and frontend dependencies from these locks. Set `APS_RUNTIME` to the path of that provisioning tree. From a fresh clone:

```bash
: "${APS_RUNTIME:?Set APS_RUNTIME to the compatible preprovisioned tree}"
cmp backend/uv.lock "$APS_RUNTIME/backend/uv.lock" &&
  cmp frontend/package-lock.json "$APS_RUNTIME/frontend/package-lock.json" &&
  ln -s "$APS_RUNTIME/frontend/node_modules" frontend/node_modules &&
  APS_PYTHON="$APS_RUNTIME/backend/.venv/bin/python" bash run.sh
```

Lock-file equality alone does not establish which dependencies are installed. The scoped WSL setup uses the already available FastAPI 0.139.0, Pydantic 2.13.4, Uvicorn 0.51.0, OR-Tools 9.15.6755, Vue 3.5.38 and Vite 8.1.0. PyTorch is declared in the backend lock but not installed in this setup; the ordinary CP-SAT path does not import it. The locks are unchanged: their artifact URLs use the Tsinghua PyPI mirror and `registry.npmmirror.com`, respectively. This is not a test of a cold package download or of the optional solver environments.

## Scope

- The checked path is a **new** order in the built-in synthetic scenario: two fixed lots on one unchanged machine, material selected only by literal type with a unit coefficient, and a single terminal order without opening finished goods, release time, expiry, or holding rules. It does not establish scheduling correctness for arbitrary input within or outside those shapes.
- The default HTTP planner rejects potentially overlapping per-unit material flows outside its recognized two-step fixed-batch case. For example, change `cut`'s minimum batch from 5 to 4 (holding the maximum at 5). `Run Plan` should report an unsupported material flow rather than show the preceding order and Gantt as a new result. The plan endpoint returns 422; the validation endpoint returns `valid: false`. This is not comprehensive model verification.
- Legacy templates and alternate solvers are experimental. The material guard can reject some older templates; a successful legacy request is not proof of inventory timing or order completion. No representative historical reschedule, completed work, locked operation, freeze fence, production input, or complex template is supported by this check. The legacy API can ignore history fields; do not submit them.
