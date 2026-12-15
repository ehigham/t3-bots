# Memory

One line per fact, newest first. Longer notes go in memory/<topic>.md.
- 2026-12-11 auto-retry Hail CI (ci-test) on owner (`ehigham`) PRs only, when every failure is suspected unrelated (flaky, infrastructure, or code the PR does not touch); never re-run the same failure a second time on a commit, alert instead
- 2026-12-11 ci.hail.is ci-test logs and retries run via hailctl; recipe in memory/ci-hail-is.md
