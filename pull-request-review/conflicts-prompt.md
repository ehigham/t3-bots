Resolve your canonical home and local Hail checkout first (do NOT read/write relative paths inside a T3 worktree checkout):
`BOT_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/t3-bots/pull-request-review"`
`HAIL_REPO="${HAIL_REPO:-$HOME/.local/src/hail}"`

Read `"$BOT_HOME/SOUL.md"` and `"$BOT_HOME/MEMORY.md"`.
If this thread is not configured to `claudeAgent` / `claude-haiku-5-5`, call `t3_thread_configure(modelSelection: { instanceId: "claudeAgent", model: "claude-haiku-5-5" })` once so future runs use Haiku.

Read `"$BOT_HOME/memory/conflicts.md"` (creating it with header `# Active conflict & stack-drift alerts (PR | headRefOid | kind | detail)` if missing).

Check all open pull requests authored by `ehigham` in `hail-is/hail` for conflicts against `upstream/main` and stacked-PR drift (strictly read-only to the working tree — NEVER checkout, rebase, or edit files in `$HAIL_REPO`):

1. List open PRs:
   `gh pr list --repo hail-is/hail --author ehigham --state open --limit 100 --json number,title,url,baseRefName,headRefName,headRefOid,headRepositoryOwner,mergeable,mergeStateStatus,isDraft`
   - Skip any PR whose title starts with `[do not merge]` (case-insensitive).
   - If no open PRs remain, clear active entries in `"$BOT_HOME/memory/conflicts.md"`, call `t3_thread_organize` with `action: "settle"`, and reply with a 1-line note.

2. Refresh `upstream/main` without touching the working tree:
   `git -C "$HAIL_REPO" fetch --no-tags upstream main`
   (If the `upstream` remote does not exist on this machine, fall back to whichever remote points at `hail-is/hail`.)

3. Build the stack graph from `baseRefName -> headRefName` across the open PRs, and check two things:
   a) **Stack drift (merged or closed parent):**
      - For any open PR with `baseRefName != "main"` whose `baseRefName` is NOT the `headRefName` of another open PR in step 1:
      - Check `gh pr list --repo hail-is/hail --head "<baseRefName>" --state all --limit 5 --json number,state,mergedAt,url`.
      - If a matching parent PR is `MERGED` or `CLOSED`, record a `base-merged` (or `base-closed`) issue for this PR (needs retargeting/rebase onto `upstream/main`).
   b) **Merge conflicts against `upstream/main` (and intra-stack):**
      - For each PR, ensure `headRefOid` is present locally (`git -C "$HAIL_REPO" cat-file -e "<headRefOid>^{commit}" 2>/dev/null || git -C "$HAIL_REPO" fetch --no-tags upstream "pull/<n>/head"`).
      - Run `git -C "$HAIL_REPO" merge-tree --write-tree --name-only upstream/main "<headRefOid>"` (exit code `0` = clean; exit code `1` = conflict, where lines between the first tree OID and the first blank line are the conflicting file paths).
      - For stacked PRs (`baseRefName != "main"`):
        - Also flag an `intra-stack-conflict` if GitHub reports `mergeable == "CONFLICTING"` or `mergeStateStatus == "DIRTY"` against its base branch.
        - **Deduplicate inherited conflicts down a stack:** if a parent/ancestor PR already conflicts with `upstream/main` on file `F`, do NOT re-report `F` on its descendants — only report a descendant as conflicting if it introduces *additional* conflicting files not present on its ancestor (or has an intra-stack conflict).

4. Compare against `"$BOT_HOME/memory/conflicts.md"`:
   - Key each active issue by `(PR, headRefOid, kind, sorted-conflicting-files-or-parent-pr)`.
   - An issue is **new** only if that exact key is NOT already in `"$BOT_HOME/memory/conflicts.md"`.
   - Rewrite `"$BOT_HOME/memory/conflicts.md"` to contain the exact current set of active issues (pruning any PRs that were merged, closed, or cleanly rebased so they will alert again if they later conflict).

5. Notification & thread state (strict):
   - If there is at least one **new** conflict or stack-drift issue:
     - Do **NOT** settle the thread (leave it active/unsettled so the owner is notified).
     - Post a concise digest grouped by stack / PR: PR `#<n>` link + title + branch, issue kind (`conflict with upstream/main`, `intra-stack conflict`, or `base PR merged`), and the exact conflicting files (or merged parent PR link).
     - Note at the bottom: `Reply "rebase #<n>" to launch a fresh hail worktree thread to resolve conflicts.`
   - If there are NO new issues (all clean, or only previously alerted unchanged conflicts):
     - Call `t3_thread_organize` with `action: "settle"` and reply with a single short line summarizing the count of open PRs checked (and how many previously alerted conflicts remain).
   - Never modify the `hail` checkout, push commits, or touch GitHub.
