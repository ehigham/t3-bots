Resolve your canonical home and local Hail checkout first (do NOT read/write relative paths inside a T3 worktree checkout):
`BOT_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/t3-bots/pull-request-review"`
`HAIL_REPO="${HAIL_REPO:-$HOME/.local/src/hail}"`

Read `"$BOT_HOME/SOUL.md"`, `"$BOT_HOME/MEMORY.md"`, and `"$BOT_HOME/memory/github-api.md"`.
If this thread is not configured to `claudeAgent` / `claude-haiku-5-5`, call `t3_thread_configure(modelSelection: { instanceId: "claudeAgent", model: "claude-haiku-5-5" })` once so future runs use Haiku.

Record the current UTC timestamp (`NOW_UTC=$(date -u +"%Y-%m-%dT%H:%M:%SZ")`) before querying so no events are missed between runs.

Read `"$BOT_HOME/memory/seen.md"`:
- If `"$BOT_HOME/memory/seen.md"` does not exist yet (first run on a fresh machine), initialize it with `last_checked: $NOW_UTC` and the currently open `review-requested:ehigham` PRs as baseline, call `t3_thread_organize` with `action: "settle"`, and stop with a short line saying baseline was initialized.

Check for NEW activity for `ehigham` since `last_checked` in `"$BOT_HOME/memory/seen.md"`:
1. Poll GitHub PR notifications:
   `gh api "/notifications?all=true&since=<last_checked>&per_page=50" --jq '.[] | select(.subject.type == "PullRequest") | {id, repo: .repository.full_name, reason, updated_at, title: .subject.title, url: .subject.url}'`
2. Also check open review requests and recently merged PRs authored by `ehigham` in `hail-is/hail`:
   - `gh pr list --repo hail-is/hail --search "is:open review-requested:ehigham" --json number,title,author,url,updatedAt`
   - `gh pr list --repo hail-is/hail --author ehigham --state merged --limit 20 --json number,title,url,baseRefName,headRefName,headRefOid,mergedAt,mergedBy,mergeCommit`
3. For each candidate PR (from step 1, or a PR in step 2 not yet in `"$BOT_HOME/memory/seen.md"`):
   - Inspect PR metadata (`author`, `state`, `html_url`, `merged_at`, `merge_commit_sha`, `base.ref`, `requested_reviewers`, `requested_teams`, `changed_files`, `additions`, `deletions`) and fetch new conversation comments, PR reviews, and inline review comments per `"$BOT_HOME/memory/github-api.md"` (skip fetching comments for already-merged `ehigham` PRs unless there is also new notification activity).
   - Identify any **new** (not already in `"$BOT_HOME/memory/seen.md"`) events matching one of these five triggers:
     a) **Review requested**: `ehigham` was newly requested (or re-requested since `last_checked`) to review an open PR **AND** `ehigham` is still currently in `requested_reviewers` (or via `requested_teams`) and has not submitted a review after that `review_requested` timestamp. Note whether requested directly or via a team.
     b) **`@ehigham` mention**: Someone other than `ehigham` mentioned `@ehigham` (case-insensitive) in a new PR body, conversation comment, review body, or inline review comment (skip if `ehigham` already replied/reviewed on that PR/thread after that comment's timestamp).
     c) **Comment or review on `ehigham`'s PR**: On a PR where `author == "ehigham"`:
        - **Human** (`user != "ehigham"`, `user_type != "Bot"`, login does not end in `[bot]` and is not `Copilot`): any new conversation comment, inline review comment, or PR review (`APPROVED`, `CHANGES_REQUESTED`, or `COMMENTED` with non-empty body) after `last_checked` — skip if `ehigham` already replied in that thread (for inline comments) or commented after it (for conversation comments).
        - **Bot** (`user_type == "Bot"`, login ends in `[bot]`, or login is `Copilot`): notify **only** when the bot raises an actual code/review issue (e.g., a new root inline review comment raising a bug/finding, a bot reply pushing back with a concrete unresolved issue, or a review reporting concrete code findings) — skip if `ehigham` already replied in that thread after it. **Skip bot noise**: PR summaries/walkthroughs (`summarize by coderabbit.ai`, `greptile_summary`, confidence scores), no-issue overviews (`No open issues`, `Approval recommended`, `No active review issues`, `Actionable comments posted: 0`), PR-template/description-check-only pre-merge warnings (e.g. CodeRabbit `Description check` with no code findings), pure acknowledgment replies (e.g. "You're right—thanks for correcting me", "Understood"), CI/status/coverage bots, and empty review wrappers (`body == ""`) whose inline comments are already covered.
     d) **Reply to `ehigham`'s comments on someone else's PR**: On a PR where `author != "ehigham"`, someone else (skipping automated bots like `*[bot]` unless they `@ehigham`-mention) posted a new comment after `last_checked` either in an inline review thread where `ehigham` previously commented, or in the PR conversation / review body on a PR where `ehigham` already commented/reviewed — skip if `ehigham` has already replied in that thread or submitted a newer review after that comment's timestamp.
     e) **My PR merged**: A PR authored by `ehigham` (in `hail-is/hail` from step 2, or in another repo from step 1) has `mergedAt >= last_checked` (and `merged:<mergeCommit.oid>` is not already in `"$BOT_HOME/memory/seen.md"`).
        - For newly merged `hail-is/hail` PRs where `headRefName` is not `main` or `master` and `"$HAIL_REPO"` exists:
          - Check if local branch `refs/heads/$headRefName` exists (`git -C "$HAIL_REPO" show-ref --verify --quiet "refs/heads/$headRefName"`).
          - If it exists:
            1. Check it is NOT checked out in `$HAIL_REPO` or any worktree (`git -C "$HAIL_REPO" worktree list --porcelain` does not contain `branch refs/heads/$headRefName`).
            2. Verify it has no local commits beyond the merged PR's `headRefOid`: either `$(git -C "$HAIL_REPO" rev-parse "refs/heads/$headRefName") == "$headRefOid"` OR `git -C "$HAIL_REPO" merge-base --is-ancestor "refs/heads/$headRefName" "$headRefOid"`.
            3. Only if BOTH checks pass, delete the local branch: `git -C "$HAIL_REPO" branch -D "$headRefName"` (never touch remote branches; `-D` is used because Hail squash/rebase merges).
            4. Record the outcome (`deleted local branch <name>` or `kept local branch <name>: <reason>`) for the digest.
4. Update `"$BOT_HOME/memory/seen.md"`:
   - Set `last_checked` to `NOW_UTC`.
   - Append any newly notified events (`date, repo#pr, kind, event_id`, using `merged, merged:<short-sha>` for merges) so they are never reported twice.
5. Notification & thread state (strict):
   - If there is at least one **new** matching event:
     - Do **NOT** settle the thread (leave it active/unsettled so the owner is notified).
     - Post a concise digest grouped by PR:
       - For `review requested`, `@mention`, `comment/review on my PR`, `bot finding`, or `reply`: PR link + title + author, trigger kind, who posted it, file/line (if inline), direct comment permalink, and a brief 1–2 line excerpt. For others' PRs, mention they can reply with a PR number for a full checklist review.
       - For `merged`: PR link + title, target base branch (`baseRefName`), merge time, merged by (if present), short merge commit SHA, and local branch cleanup status (deleted, kept with reason, or not present locally).
   - If there are NO new matching events:
     - Call `t3_thread_organize` with `action: "settle"` and reply with a single short line (e.g. `No new review requests, @mentions, PR comments/bot findings, replies, or merged PRs since <last_checked>.`).
   - Never post comments, submit reviews, or modify anything on GitHub.
