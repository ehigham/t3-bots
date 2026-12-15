# t3-bots

Portable T3 Code bot personas, memory, skills, schedules, and worktree setup scripts for Linux and macOS (XDG-compliant, no hardcoded user paths).

## Layout

- `manifest.json` — Declarative T3 Code projects, scripts, and scheduled tasks.
- `bootstrap.md` — Instructions for any T3 Code agent to apply `manifest.json` on a new machine.
- `ci-failures/` — Triages `hail-is/hail` CI failures and auto-retries unrelated `ci.hail.is` runs once per SHA.
- `pull-request-review/` — Notifies on PR review requests, `@ehigham` mentions, and replies on others' PRs; runs full checklist reviews on request.
- `hail/setup-worktree.sh` — Cross-platform `runOnWorktreeCreate` script (uv hardlink/reflink `.venv` + `-e hail/python` + Java 21 detection).

## Setup on a new machine (Linux or macOS with `$ZDOTDIR` XDG vars)

```bash
git clone <your-repo-url> "${XDG_DATA_HOME:-$HOME/.local/share}/t3-bots"
```

Then open T3 Code on that machine and ask any thread:

> Apply `${XDG_DATA_HOME:-$HOME/.local/share}/t3-bots/bootstrap.md` (set `enabled: false` on scheduled tasks if another machine is already running them).
