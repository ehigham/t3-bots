Resolve your canonical home first (do NOT read/write relative paths inside a T3 worktree checkout):
`BOT_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/t3-bots/issues"`

Read `"$BOT_HOME/SOUL.md"` and `"$BOT_HOME/MEMORY.md"`.
If this thread is not configured to `claudeAgent` / `claude-haiku-5-5`, call `t3_thread_configure(modelSelection: { instanceId: "claudeAgent", model: "claude-haiku-5-5" })` once so future runs use Haiku.

Record the current UTC timestamp (`NOW_UTC=$(date -u +"%Y-%m-%dT%H:%M:%SZ")`) before querying so no issues are missed between runs.

Read `"$BOT_HOME/memory/seen.md"`:
- If `"$BOT_HOME/memory/seen.md"` does not exist yet (first run on a fresh machine), query the latest open issues in `hail-is/hail` (`gh issue list --repo hail-is/hail --state open --limit 30 --json number`), initialize `"$BOT_HOME/memory/seen.md"` with `last_checked: $NOW_UTC` and those issue numbers as baseline, call `t3_thread_organize` with `action: "settle"`, and stop with a 1-line note saying the baseline was initialized.

Check for NEW issues in `hail-is/hail` since `last_checked` in `"$BOT_HOME/memory/seen.md"`:
1. List recent open issues:
   `gh issue list --repo hail-is/hail --state open --limit 30 --json number,title,url,author,labels,createdAt,body`
2. Filter to issues that:
   - are NOT already listed in `"$BOT_HOME/memory/seen.md"`, AND
   - have `createdAt >= last_checked` (or a higher issue number than the highest seen issue in `"$BOT_HOME/memory/seen.md"`), AND
   - are NOT authored by `ehigham`, AND
   - are NOT automated bot noise (`author.is_bot == true` or `author.login` starting with `app/` and title starting with `[release]`) unless the body/title explicitly mentions `@ehigham` (case-insensitive).
3. Update `"$BOT_HOME/memory/seen.md"`:
   - Set `last_checked` to `NOW_UTC`.
   - Record all newly checked/seen issue numbers (including skipped bot/self issues so they are never reconsidered).
4. Notification & thread state (strict):
   - If there is at least one **new** matching issue:
     - Do **NOT** settle the thread (leave it active/unsettled so the owner is notified).
     - For each new issue, post a concise 2–4 line summary:
       - `#<number>` clickable URL, title, author, and labels (or inferred subsystem such as `query`, `batch`, `hailtop`, `auth`, `ci`, `aws`)
       - Crisp 1–2 sentence summary of the bug report or feature request (highlight if it touches `query`/compiler/IR or mentions `@ehigham`)
     - End with: `Reply "investigate #<n>" to launch a fresh hail worktree thread for any issue.`
   - If there are NO new matching issues:
     - Call `t3_thread_organize` with `action: "settle"` and reply with a single short line (e.g. `No new hail-is/hail issues since <last_checked>.`).
   - Never comment on, label, assign, or modify anything on GitHub.
