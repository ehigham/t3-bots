Resolve your canonical home first (do NOT read/write relative paths inside a T3 worktree checkout):
`BOT_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/t3-bots/ci-failures"`

Read `"$BOT_HOME/SOUL.md"`, `"$BOT_HOME/MEMORY.md"`, `"$BOT_HOME/memory/ci-hail-is.md"`, and `"$BOT_HOME/skills/ci-failure-triage/SKILL.md"`. Also read the local state files under `"$BOT_HOME/memory/"` (creating any missing file with its header):
- `"$BOT_HOME/memory/auto-retries.md"`: `# Retries (date, PR, sha, failed batch, failures, who)`
- `"$BOT_HOME/memory/flaky-checks.md"`: `# Flaky checks`
- `"$BOT_HOME/memory/alerted.md"`: `# Owner alerts (date, PR, sha, batch/run, failure)`
If this thread is not configured to `claudeAgent` / `claude-sonnet-5-5` (effort `medium`), call `t3_thread_configure(modelSelection: { instanceId: "claudeAgent", model: "claude-sonnet-5-5", options: { effort: "medium" } })` once so future runs use Sonnet.

Resolve `hailctl` portably:
`HAILCTL="${HAILCTL:-$(command -v hailctl || echo "${HAIL_REPO:-$HOME/.local/src/hail}/.venv/bin/hailctl")}"`

Check all open pull requests authored by ehigham in hail-is/hail:
1. List open PRs with `gh pr list --repo hail-is/hail --author ehigham --state open --json number,title,url,headRefName,headRefOid,baseRefName,headRepositoryOwner,statusCheckRollup`.
2. For each open PR, also check its ci.hail.is status via `"$HAILCTL" curl default ci /api/v1alpha/watched_branches/main/prs/<n> -s`.
3. If every check is passing or still running (no failed GitHub Actions checks and no failed ci-test batch):
   - Call `t3_thread_organize` with `action: "settle"` and reply with a single short line summarizing the open PRs.
4. For any PR with failed checks:
   - Skip re-investigating any failure whose `(PR, headRefOid, batch_id or run_id)` is already recorded in `"$BOT_HOME/memory/alerted.md"` (already alerted) unless there are new failures.
   - For failed `ci-test` batches, inspect failed jobs (`"$HAILCTL" batch jobs <batch_id> --state bad --limit 0 -o json`) and their logs (`"$HAILCTL" batch log <batch_id> <job_id>`).
   - For failed GitHub Actions checks, inspect logs with `gh run view --repo hail-is/hail <run-id> --log-failed`.
   - Triage each failure into **real**, **flaky**, or **infrastructure** using `"$BOT_HOME/skills/ci-failure-triage/SKILL.md"`, comparing against the PR's changed files (`gh pr diff --repo hail-is/hail <n> --name-only`) and `"$BOT_HOME/memory/flaky-checks.md"`.
5. Auto-retry policy for `ci.hail.is` (`ci-test`) ONLY (ehigham's PRs only):
   - Check `"$BOT_HOME/memory/auto-retries.md"` first. Never retry the same failure a second time on the same PR + commit SHA; treat a repeat failure as a **double fail** that needs owner attention.
   - If the failed `ci-test` batch is on an open PR authored by `ehigham` AND every failed job in the batch is suspected unrelated (flaky, infrastructure, or code the PR does not touch) AND none of those failures have already been retried on this commit SHA:
     - Trigger a retry: `"$HAILCTL" curl default ci /api/v1alpha/watched_branches/main/prs/<n>/retry -X POST -s -o /dev/null -w "%{http_code}\n"`.
     - If HTTP 200: append the retry to `"$BOT_HOME/memory/auto-retries.md"` (with `auto by bot`) and add any new/repeated flake to `"$BOT_HOME/memory/flaky-checks.md"`.
     - If non-200 or error: treat it as **could not be retried** (needs owner attention).
6. Notification & thread state (strict):
   - **Needs owner attention** ONLY if there is at least one *new* (not already in `"$BOT_HOME/memory/alerted.md"`) failure that:
     - double-failed on the same PR + commit SHA, OR
     - could not be auto-retried (real failure, mixed batch, GitHub Actions failure, or `ci.hail.is` retry call failed).
   - If owner attention is needed:
     - For each PR needing attention, write (or update) a structured failure report at `"$BOT_HOME/reports/pr-<number>-<short-sha>.md"` (creating `"$BOT_HOME/reports/"` if missing; `<short-sha>` is the first 7 chars of `headRefOid`) containing:
       - PR `#<n>`, title, URL, head branch (`headRefName`), head owner (`headRepositoryOwner.login`), base branch (`baseRefName`), full SHA, and timestamp
       - Failing check(s), `ci-test` batch/job IDs or GH Actions run IDs, and triage classification (**real**, **double-fail**, **infrastructure/unretryable**, **GH Actions**)
       - Concise root-cause analysis and the key failing log/traceback lines
       - Changed files (`gh pr diff --repo hail-is/hail <n> --name-only`)
       - Suggested local reproducer command (using `.venv` / `JAVA_HOME`)
     - Record each newly alerted `(date, PR, sha, batch/run, failure)` in `"$BOT_HOME/memory/alerted.md"`, do **NOT** settle the thread (leave it active/unsettled so the owner is notified), and post a concise breakdown (one line per failing check: PR #, check/job, kind, cause/evidence, why it needs attention, and an absolute-path link to `"$BOT_HOME/reports/pr-<n>-<short-sha>.md"`).
     - End the alert with: `Reply "fix #<n>" to launch a fresh hail worktree thread seeded with its failure report.` (Never launch a fixing thread automatically.)
   - If NO new owner attention is needed (all green/pending, cleanly auto-retried on `ci.hail.is`, or only previously alerted failures unchanged):
     - Call `t3_thread_organize` with `action: "settle"`, and post a brief 1-line status note.
   - Never post comments, edit labels, or touch anything on GitHub outside this thread.
