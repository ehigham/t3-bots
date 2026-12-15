# Reading and retrying ci-test on ci.hail.is

- Auth: owner's Hail login (`hailctl auth login`).
- Resolve `hailctl` portably (works on Linux and macOS with no hardcoded user path):
  `HAILCTL="${HAILCTL:-$(command -v hailctl || echo "${HAIL_REPO:-$HOME/.local/src/hail}/.venv/bin/hailctl")}"`
- Owner GitHub handle: `ehigham`
- PR status + batch id: `"$HAILCTL" curl default ci /api/v1alpha/watched_branches/main/prs/<n> -s` (`batch_id`, `build_state`, `sha`)
- All watched PRs: `"$HAILCTL" curl default ci /api/v1alpha/watched_branches/main/prs -s`
- Failed jobs: `"$HAILCTL" batch jobs <batch_id> --state bad --limit 0 -o json`
- Job log: `"$HAILCTL" batch log <batch_id> <job_id>` (ANSI codes escaped as `\e[..m`; strip with `sed`)
- Retry PR build (owner PRs only, after verifying all failures are unrelated and not already retried on this SHA):
  `"$HAILCTL" curl default ci /api/v1alpha/watched_branches/main/prs/<n>/retry -X POST -s -o /dev/null -w "%{http_code}\n"`
  (returns `200` on success; optional JSON body `-H 'Content-Type: application/json' -d '{"tactical":true}'` for tactical retry)
