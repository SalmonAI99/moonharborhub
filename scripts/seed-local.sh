#!/usr/bin/env bash
# Seed local stand-ins for the submissions repo and trajectory store from the
# local MoonHarbor jobs, then build the hub. LOCAL ONLY: never pushes anywhere
# but bare repos under ROOT. Re-runnable (wipes ROOT first).
# Usage: scripts/seed-local.sh <scratch-root-abs-path>
set -u
ROOT=${1:?usage: seed-local.sh <scratch dir (absolute)>}
case "$ROOT" in /*) ;; *) echo "ROOT must be absolute" >&2; exit 2;; esac
HUB=$(cd "$(dirname "$0")/.." && pwd)
MH=${MOONHARBOR_REPO:-$HOME/Projects/moonharbor}
JOBS=$MH/.moonharbor/jobs
GIT="git -c user.name=seed -c user.email=seed@localhost"

rm -rf "$ROOT"; mkdir -p "$ROOT"
export MOONHARBOR_REGISTRY_DIR=$ROOT/registry
export MOONHARBOR_TRAJECTORIES=$ROOT/trajectories
unset MOONHARBOR_REGISTRY
case "$MOONHARBOR_TRAJECTORIES" in /*) ;; *) echo "unsafe trajectory store" >&2; exit 2;; esac

# 1. bare registry from the template
tpl=$ROOT/template-work
mkdir -p "$tpl"; cp -R "$HUB/submissions-template/." "$tpl/"
$GIT -C "$tpl" init -q -b main && $GIT -C "$tpl" add -A && $GIT -C "$tpl" commit -q -m "seed template"
git init -q --bare -b main "$ROOT/submissions.git"
$GIT -C "$tpl" push -q "$ROOT/submissions.git" main

# 2. upload every job (local registry only)
: > "$ROOT/uploads.log"
for job in "$JOBS"/*/; do
  job=${job%/}
  echo "=== $(basename "$job")" >> "$ROOT/uploads.log"
  if (cd "$MH" && ./moonharbor upload "$job" --registry "$ROOT/submissions.git") >> "$ROOT/uploads.log" 2>&1
  then echo "OK      $(basename "$job")" | tee -a "$ROOT/summary.log"
  else echo "REFUSED $(basename "$job")" | tee -a "$ROOT/summary.log"; fi
done

# 3. merge upload/* branches into main
w=$ROOT/merge-work
git clone -q "$ROOT/submissions.git" "$w"
for b in $(git -C "$w" branch -r | grep 'origin/upload/' | sed 's|^ *||'); do
  $GIT -C "$w" merge -q --no-edit "$b" >> "$ROOT/merge.log" 2>&1 || { echo "merge failed: $b" >&2; $GIT -C "$w" merge --abort; }
done
$GIT -C "$w" push -q origin main
git clone -q "$ROOT/submissions.git" "$ROOT/data"

# 4. check + build
(cd "$HUB" && moon run --release src/cmd/moonharborhub -- check --data "$ROOT/data") > "$ROOT/check.log" 2>&1
(cd "$HUB" && moon run --release src/cmd/moonharborhub -- build --data "$ROOT/data" --out "$ROOT/site" \
  --blog "$HUB/blog" --static "$HUB/static" --trajectories "$ROOT/trajectories") > "$ROOT/build.log" 2>&1
echo "done; serve with: moon run --release src/cmd/moonharborhub -- serve --dir $ROOT/site --port 8765"
