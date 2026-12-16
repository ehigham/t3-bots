# t3-bots

Portable T3 Code bot personas, memory, skills, schedules, and worktree setup scripts for Linux and macOS (XDG-compliant, no hardcoded user paths).

## Layout

- `manifest.json` — Declarative T3 Code projects, scripts, and scheduled tasks.
- `bootstrap.md` — Instructions for any T3 Code agent to apply `manifest.json` on a new machine.
- `ci-failures/` — Triages `hail-is/hail` CI failures, auto-retries unrelated `ci.hail.is` runs once per SHA, writes failure reports under `reports/`, and breaks out into a `hail` worktree thread on request.
- `pull-request-review/` — Notifies on PR review requests, `@ehigham` mentions, comments/reviews and bot-raised issues on `ehigham`'s PRs, replies on others' PRs, merged `ehigham` PRs, and merge conflicts / stacked-PR drift against `upstream/main`; runs full checklist reviews or rebase breakouts on request.
- `issues/` — Watches `hail-is/hail` for newly opened issues and supports on-demand investigation breakouts into a `hail` worktree thread.
- `t3-hygiene/` — Weekly read-only audit of stale/merged T3 threads and `hail` worktrees, with one-reply archive & prune approval.
- `hail/setup-worktree.sh` — Cross-platform `runOnWorktreeCreate` script (uv hardlink/reflink `.venv` + `-e hail/python` + Java 21 detection + IntelliJ IDEA / Mill BSP config copy).

## Setup on a new machine (Linux or macOS with `$ZDOTDIR` XDG vars)

```bash
git clone <your-repo-url> "${XDG_DATA_HOME:-$HOME/.local/share}/t3-bots"
```

Then open T3 Code on that machine and ask any thread:

> Apply `${XDG_DATA_HOME:-$HOME/.local/share}/t3-bots/bootstrap.md` (set `enabled: false` on scheduled tasks if another machine is already running them).
