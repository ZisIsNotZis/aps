#!/usr/bin/env bash
# Local workbench. Run in an interactive Bash terminal; Ctrl+C stops both.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
B="$ROOT/backend"
F="$ROOT/frontend"
PYTHON="${APS_PYTHON:-$B/.venv/bin/python}"
export BACKEND_PORT="${BACKEND_PORT:-8000}"
FRONTEND_PORT="${FRONTEND_PORT:-5173}"
mode="${1:-both}"
case "$mode" in
  both|-b|-f) ;;
  *) echo 'Usage: bash run.sh [-b|-f]' >&2; exit 2 ;;
esac
if [[ "$mode" != -f && ! -x "$PYTHON" ]]; then
  echo 'Backend environment missing. See README Quick start.' >&2
  exit 1
fi
if [[ "$mode" != -b && ! -f "$F/node_modules/vite/bin/vite.js" ]]; then
  echo 'Frontend dependencies missing. See README Quick start.' >&2
  exit 1
fi
if [[ "$mode" == both && "$BACKEND_PORT" == "$FRONTEND_PORT" ]]; then
  echo 'Choose distinct BACKEND_PORT and FRONTEND_PORT values.' >&2
  exit 2
fi

# Keep service processes out of the terminal foreground group: only the
# launcher receives Ctrl+C, then sends each service group one SIGTERM.
if ! command -v setsid >/dev/null 2>&1; then
  echo 'This launcher requires setsid (util-linux on Linux/WSL).' >&2
  exit 1
fi
pids=()
cleanup() {
  trap '' INT TERM
  if ((${#pids[@]})); then
    for pid in "${pids[@]}"; do
      kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
    done
    for pid in "${pids[@]}"; do wait "$pid" || true; done
  fi
}
trap cleanup EXIT
trap 'exit 0' INT
trap 'exit 143' TERM

if [[ "$mode" != -f ]]; then
  (cd "$B" && exec setsid "$PYTHON" -B -m uvicorn main:app --host 127.0.0.1 --port "$BACKEND_PORT") &
  pids+=("$!")
fi
if [[ "$mode" != -b ]]; then
  (cd "$F" && exec setsid node node_modules/vite/bin/vite.js --host 127.0.0.1 --port "$FRONTEND_PORT" --strictPort --configLoader runner) &
  pids+=("$!")
fi
# If either service stops, do not leave the other one running.
wait -n "${pids[@]}"
