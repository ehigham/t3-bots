Read SOUL.md, MEMORY.md, and memory/github-api.md.

Record the current UTC timestamp (`NOW_UTC=$(date -u +"%Y-%m-%dT%H:%M:%SZ")`) before querying so no events are missed between runs.

Read `memory/seen.md`:
- If `memory/seen.md` does not exist yet (first run on a fresh machine), initialize it with `last_checked: $NOW_UTC` and the currently open `review-requested:ehigham` PRs as baseline, call `t3_thread_organize` with `action: "settle"`, and stop with a short line saying baseline was initialized.

Check for NEW activity for `ehigham` since `last_checked` in `memory/seen.md`:
1. Poll GitHub PR notifications:
   `gh api "/notifications?all=true&since=<last_checked>&per_page=50" --jq '.[] | select(.subject.type == "PullRequest") | {id, repo: .repository.full_name, reason, updated_at, title: .subject.title, url: .subject.url}'`
2. Also check open review requests in `hail-is/hail`:
   `gh pr list --repo hail-is/hail --search "is:open review-requested:ehigham" --json number,title,author,url,updatedAt`
3. For each candidate PR (from step 1 or a PR in step 2 not yet in `memory/seen.md`):
   - Inspect PR metadata (`author`, `state`, `html_url`, `requested_reviewers`, `requested_teams`, `changed_files`, `additions`, `deletions`) and fetch new conversation comments, PR reviews, and inline review comments per `memory/github-api.md`.
   - Identify any **new** (not already in `memory/seen.md` and not authored by `ehigham`) events matching one of these three triggers:
     a) **Review requested**: `ehigham` was newly requested (or re-requested since `last_checked`) to review an open PR. Note whether requested directly or via a team.
     b) **`@ehigham` mention**: Someone other than `ehigham` mentioned `@ehigham` (case-insensitive) in a new PR body, conversation comment, review body, or inline review comment.
     c) **Reply to `ehigham`'s comments on someone else's PR**: On a PR where `author != "ehigham"`, someone else (skipping automated bots like `*[bot]` unless they `@ehigham`-mention) posted a new comment after `last_checked` either in an inline review thread where `ehigham` previously commented, or in the PR conversation / review body on a PR where `ehigham` already commented/reviewed.
4. Update `memory/seen.md`:
   - Set `last_checked` to `NOW_UTC`.
   - Append any newly notified events (`date, repo#pr, kind, event_id`) so they are never reported twice.
5. Notification & thread state (strict):
   - If there is at least one **new** matching event:
     - Do **NOT** settle the thread (leave it active/unsettled so the owner is notified).
     - Post a concise digest grouped by PR: PR link + title + author, trigger kind (`review requested`, `@mention`, or `reply`), who pinged them, file/line (if inline), direct comment permalink, and a brief 1–2 line excerpt. Mention they can reply with a PR number for a full checklist review.
   - If there are NO new matching events:
     - Call `t3_thread_organize` with `action: "settle"` and reply with a single short line (e.g. `No new review requests, @mentions, or replies since <last_checked>.`).
   - Never post comments, submit reviews, or modify anything on GitHub.
