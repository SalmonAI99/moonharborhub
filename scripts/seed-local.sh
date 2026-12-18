#!/usr/bin/env bash
# Seed local stand-ins for the submissions repo and trajectory store from the
# local MoonHarbor jobs, then build the hub. LOCAL ONLY: never pushes anywhere
# but bare repos under ROOT.
#
# Usage: scripts/seed-local.sh <scratch-root-abs-path>
#        scripts/seed-local.sh --check-root <path>   (guard only, deletes nothing)
#
# ROOT is cleared only if it does not exist, is empty, or already holds the
# marker file $ROOT/.moonharbor-seed written by a previous run.
set -euo pipefail

check_root() {
  local root=$1 p
  case "$root" in /*) ;; *) echo "refused: ROOT must be absolute: $root" >&2; return 1;; esac
  while [ "${root%/}" != "$root" ] && [ "$root" != "/" ]; do root=${root%/}; done
  local -a cands=("$root")
  if [ -d "$root" ]; then cands+=("$(cd -P "$root" && pwd -P)"); fi
  for p in "${cands[@]}"; do
    local n; n=$(printf '%s' "$p" | tr '/' '\n' | grep -c . || true)
    if [ "$p" = "/" ] || [ "$n" -lt 3 ]; then echo "refused: too shallow: $p" >&2; return 1; fi
    local h
    for h in "$HOME" "$(cd -P "$HOME" && pwd -P)"; do
      if [ "$p" = "$h" ] || [ "${h#"$p"/}" != "$h" ]; then
        echo "refused: ROOT is HOME or an ancestor of HOME: $p" >&2; return 1
      fi
    done
  done
  if [ -e "$root" ] && [ ! -d "$root" ]; then echo "refused: not a directory: $root" >&2; return 1; fi
  if [ -d "$root" ] && [ -n "$(ls -A "$root")" ] && [ ! -f "$root/.moonharbor-seed" ]; then
    echo "refused: $root is non-empty and has no .moonharbor-seed marker" >&2; return 1
  fi
  return 0
}

if [ "${1:-}" = "--check-root" ]; then
  check_root "${2:?usage: seed-local.sh --check-root <path>}" && echo "ok"
  exit $?
fi

ROOT=${1:?usage: seed-local.sh <scratch dir (absolute)>}
while [ "${ROOT%/}" != "$ROOT" ] && [ "$ROOT" != "/" ]; do ROOT=${ROOT%/}; done
check_root "$ROOT"

HUB=$(cd "$(dirname "$0")/.." && pwd)
MH=${MOONHARBOR_REPO:-$HOME/Projects/moonharbor}
JOBS=$MH/.moonharbor/jobs
GIT="git -c user.name=seed -c user.email=seed@localhost"

rm -rf "$ROOT"; mkdir -p "$ROOT"
touch "$ROOT/.moonharbor-seed"
export MOONHARBOR_REGISTRY_DIR=$ROOT/registry
export MOONHARBOR_TRAJECTORIES=$ROOT/trajectories
unset MOONHARBOR_REGISTRY

# 1. bare registry from the template
tpl=$ROOT/template-work
mkdir -p "$tpl"; cp -R "$HUB/submissions-template/." "$tpl/"
$GIT -C "$tpl" init -q -b main
$GIT -C "$tpl" add -A
$GIT -C "$tpl" commit -q -m "seed template"
git init -q --bare -b main "$ROOT/submissions.git"
$GIT -C "$tpl" push -q "$ROOT/submissions.git" main

# 2. upload every job (local registry only); per-job failures are expected
: > "$ROOT/uploads.log"; : > "$ROOT/summary.log"
for job in "$JOBS"/*/; do
  job=${job%/}
  echo "=== $(basename "$job")" >> "$ROOT/uploads.log"
  if (cd "$MH" && ./moonharbor upload "$job" --registry "$ROOT/submissions.git") >> "$ROOT/uploads.log" 2>&1; then
    echo "OK      $(basename "$job")" | tee -a "$ROOT/summary.log"
  else
    echo "REFUSED $(basename "$job")" | tee -a "$ROOT/summary.log"
  fi
done
echo "uploads: $(grep -c '^OK' "$ROOT/summary.log" || true) OK / $(grep -c '^REFUSED' "$ROOT/summary.log" || true) REFUSED"

# 3. merge upload/* branches into main
w=$ROOT/merge-work
git clone -q "$ROOT/submissions.git" "$w"
for b in $(git -C "$w" branch -r | sed 's|^ *||' | grep '^origin/upload/' || true); do
  $GIT -C "$w" merge -q --no-edit "$b" >> "$ROOT/merge.log" 2>&1
done
$GIT -C "$w" push -q origin main
git clone -q "$ROOT/submissions.git" "$ROOT/data"

# 4. check: only trajectories dataset/revision format errors are acceptable
(cd "$HUB" && moon run --release src/cmd/moonharborhub -- check --data "$ROOT/data") > "$ROOT/check.log" 2>&1 || true
bad=$(grep -v '^$' "$ROOT/check.log" | grep -v -E 'trajectories\.(dataset "local" is not owner/name|revision must be 40 lowercase hex characters)$' || true)
if [ -n "$bad" ]; then echo "check: unexpected errors:" >&2; echo "$bad" >&2; exit 1; fi
echo "check: $(grep -c . "$ROOT/check.log" || true) expected trajectories dataset/revision format errors, nothing else"

# 5. build
(cd "$HUB" && moon run --release src/cmd/moonharborhub -- build --data "$ROOT/data" --out "$ROOT/site" \
  --blog "$HUB/blog" --static "$HUB/static" --trajectories "$ROOT/trajectories") > "$ROOT/build.log" 2>&1
tail -1 "$ROOT/build.log"
echo "done; serve with: moon run --release src/cmd/moonharborhub -- serve --dir $ROOT/site --port 8765"
