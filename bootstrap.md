# Bootstrap T3 Code Bots & Project Scripts

Run this procedure idempotently on any machine where this repository is cloned (typically `${XDG_DATA_HOME:-$HOME/.local/share}/t3-bots`).

## Steps

1. Resolve `BOTS_ROOT` as the absolute path of the directory containing this file (`manifest.json`).
2. Read `manifest.json` and call `t3_project_list` to inspect existing T3 Code projects.
3. Ask the user (only if they did not already specify) whether scheduled tasks on this machine should start `enabled: true` or `enabled: false`.
   - **Important:** Do not enable the same polling/auto-retry schedules on two always-on machines simultaneously; secondary machines (e.g. a laptop used alongside a primary desktop) should usually use `enabled: false` unless the primary machine is paused or offline.
4. For each entry in `manifest.json` → `bots`:
   - Compute `workspaceRoot = "$BOTS_ROOT/<bot.path>"`.
   - Find an existing project matching `workspaceRoot` or `bot.title`.
     - If missing: call `t3_project_create(title: bot.title, workspaceRoot)`.
   - Call `t3_project_update` to apply `pinned`, `defaultThreadEnvMode`, `projectIcon`, and `defaultModelSelection` (if present in `manifest.json` and that provider/model is available on this machine via `orchestrator_capabilities`).
   - Call `list_scheduled_tasks(projectId)` for that bot project.
   - For each schedule in `bot.schedules`:
     - Read the prompt text from `"$BOTS_ROOT/<schedule.promptFile>"`.
     - If a task with the same `title` exists, update it with `schedule_task(scheduledTaskId, prompt, schedule, freshSession, enabled)`; otherwise create it with `schedule_task(projectId, title, prompt, schedule, bindToCurrentThread: false, freshSession: true, enabled)`.
5. For each entry in `manifest.json` → `repoScripts`:
   - Find the matching project in `t3_project_list` (by `repositoryIdentity.displayName == matchRepo` or `title == fallbackTitle`).
   - If found, read its existing `scripts` via `t3_project_read`, upsert the entry by `script.id` (preserving any other scripts), and save `scripts` (and `faviconPath`, if specified) via `t3_project_update`.
   - If the repo isn't registered in T3 Code on this machine yet, skip and report that it wasn't found.
6. Ensure `hail/setup-worktree.sh` is executable (`chmod +x "$BOTS_ROOT/hail/setup-worktree.sh"`).
7. Summarize created/updated projects, schedules (with next run times or paused state), and repo scripts.
