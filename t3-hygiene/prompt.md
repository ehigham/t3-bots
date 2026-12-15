Resolve your canonical home and local Hail checkout first (do NOT read/write relative paths inside a T3 worktree checkout):
`BOT_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/t3-bots/t3-hygiene"`
`HAIL_REPO="${HAIL_REPO:-$HOME/.local/src/hail}"`

Read `"$BOT_HOME/SOUL.md"` and `"$BOT_HOME/MEMORY.md"`.
If this thread is not configured to `claudeAgent` / `claude-haiku-5-5`, call `t3_thread_configure(modelSelection: { instanceId: "claudeAgent", model: "claude-haiku-5-5" })` once so future runs use Haiku.

Read `"$BOT_HOME/memory/reported.md"` (creating it with header `# Reported hygiene items (id | kind | status | last_seen)` if missing).

Perform a strictly read-only weekly audit of T3 Code threads and local git worktrees:

1. **Inspect T3 Code threads:**
   - Call `t3_thread_list(allProjects: true, limit: 100)`.
   - Exclude persistent bot threads (threads whose project is `CI Failures`, `Pull Requests`, `PRs`, `Issues`, or `t3-hygiene`) and any thread currently `running` or `waiting`.
   - For each remaining thread:
     - If it has linked `pullRequests`, check their current state (`gh pr view --repo hail-is/hail <n> --json state,mergedAt,url` if needed).
     - Flag the thread if:
       - all linked PRs are `MERGED` or `CLOSED`, OR
       - `settled == true` and `updatedAt` is older than 14 days.

2. **Inspect git worktrees & disk usage:**
   - Run `git -C "$HAIL_REPO" worktree list --porcelain` and `du -sh "$HOME/.t3/worktrees/hail"/* 2>/dev/null || true`.
   - Note any `prunable` worktree metadata entries.
   - For each non-main worktree directory:
     - Check branch name, last commit date (`git -C <path> log -1 --format=%ci`), dirty/untracked count (`git -C <path> status --porcelain | wc -l`), unpushed commits (`git -C <path> rev-list --count @{u}..HEAD 2>/dev/null || git -C <path> rev-list --count upstream/main..HEAD 2>/dev/null`), and disk size (`du -sh <path>`).
     - Look up any matching PR on `hail-is/hail`: `gh pr list --repo hail-is/hail --head "<branch>" --state all --limit 5 --json number,state,mergedAt,url`.
     - Flag the worktree if its PR is `MERGED`/`CLOSED`, it is `prunable`, or its last commit/mtime is older than 14 days.

3. **Classify flagged items:**
   - **Safe to archive & remove:** PR `MERGED`/`CLOSED` (or `prunable` metadata), clean working tree (0 dirty/untracked files), 0 unpushed commits, and thread already settled (or no thread bound).
   - **Needs a look:** dirty working tree, unpushed commits, open PR on a settled/stale thread, or >14d stale with no PR.

4. **Deduplicate against `"$BOT_HOME/memory/reported.md"`:**
   - Key each item by `(id_or_path, category)` where `category` is `safe` or `needs-look`.
   - An item is **new** if its `(id_or_path, category)` is NOT already in `"$BOT_HOME/memory/reported.md"` (so an item that transitions from `needs-look` to `safe` after its PR merges DOES alert!).
   - Rewrite `"$BOT_HOME/memory/reported.md"` to reflect the current flagged set (pruning anything already cleaned up).

5. **Notification & thread state (strict):**
   - If there is at least one **new** flagged item (or newly `safe` item):
     - Do **NOT** settle the thread (leave it active/unsettled so the owner is notified).
     - Present a concise report split into **Safe to archive & remove** and **Needs a look** (always mentioning threads by their `link` verbatim, plus worktree path, branch/PR status, dirty/unpushed status, and disk size).
     - End with: `Reply "prune all safe" or name specific items to archive threads and remove worktrees.`
   - If there are NO new items:
     - Call `t3_thread_organize` with `action: "settle"` and reply with a 1-line summary of threads/worktrees checked.
   - Never archive threads, delete worktrees, or run `git worktree prune` automatically during scheduled runs.
