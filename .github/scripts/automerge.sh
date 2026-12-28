#!/usr/bin/env bash
set -euo pipefail

pr="${PR_URL:-${1:-}}"
max_attempts="${MAX_ATTEMPTS:-5}"

if [[ -z $pr ]]; then
  echo "Usage: PR_URL=<url> bash $0" >&2
  exit 2
fi

out="$(mktemp)"
err="$(mktemp)"
trap 'rm -f -- "$out" "$err"' EXIT

attempt=1
while ((attempt <= max_attempts)); do
  echo "attempt $attempt/$max_attempts: gh pr merge --auto --squash $pr"
  if gh pr merge --auto --squash "$pr" >"$out" 2>"$err"; then
    # exit 0 only means GitHub accepted the request; the merge itself may
    # still be waiting on required checks.
    echo "automerge request accepted (squash). merge may still be pending required checks"
    cat "$out"
    exit 0
  fi
  echo "automerge request failed"
  cat "$err" >&2
  if grep -q "Base branch was modified" "$err"; then
    echo "detected base-branch race. rebase-updating PR branch then retrying"
    gh pr update-branch --rebase "$pr" || true
  elif grep -q "Protected branch rules not configured for this branch" "$err"; then
    echo "detected transient branch-rules evaluation error. waiting and retrying"
    gh pr view "$pr" --json mergeable,mergeStateStatus >/dev/null || true
  elif grep -q "Pull request is in unstable status" "$err"; then
    echo "detected transient unstable status. waiting and retrying"
    gh pr view "$pr" --json mergeable,mergeStateStatus >/dev/null || true
  else
    echo "non-retryable failure."
    exit 1
  fi
  sleep_time=$((3 + RANDOM % 6))
  echo "sleeping ${sleep_time}s before retry"
  sleep "$sleep_time"
  attempt=$((attempt + 1))
done

echo "exceeded retries ($max_attempts)" >&2
exit 1
