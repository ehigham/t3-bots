# GitHub API recipes for PR notifications

Owner handle: `ehigham`

## 1. Poll notifications since `last_checked`
```bash
gh api "/notifications?all=true&since=<LAST_CHECKED_ISO>&per_page=50" \
  --jq '.[] | select(.subject.type == "PullRequest") | {id, repo: .repository.full_name, reason, updated_at, title: .subject.title, url: .subject.url}'
```
Relevant reasons:
- `review_requested` — review requested (directly or via team; inspect PR's `requested_reviewers` / `requested_teams` to note which)
- `mention` — `@ehigham` mentioned
- `author` / `comment` / `subscribed` / `state_change` — if PR `author == "ehigham"`, inspect new human comments/reviews and bot-raised code/review issues; if PR `author != "ehigham"`, check if someone else replied to a comment/thread `ehigham` participated in

## 2. Inspect a PR's details, comments, and review threads
Given `repo` (`owner/name`) and PR `number` (from `subject.url`):
- PR metadata (author, requested reviewers, html_url, state):
  `gh api "/repos/<repo>/pulls/<n>" --jq '{number, state, title, html_url, author: .user.login, requested_reviewers: [.requested_reviewers[].login], requested_teams: [.requested_teams[].slug], additions, deletions, changed_files}'`
- Conversation comments since `last_checked`:
  `gh api "/repos/<repo>/issues/<n>/comments?since=<LAST_CHECKED_ISO>" --jq '.[] | {id, user: .user.login, user_type: .user.type, created_at, html_url, body}'`
- Inline review comments (full list to find threads where `ehigham` participated, then check new replies since `last_checked`):
  `gh api "/repos/<repo>/pulls/<n>/comments?per_page=100" --paginate --jq '.[] | {id, in_reply_to_id, path, line, original_line, user: .user.login, user_type: .user.type, created_at, html_url, body}'`
  A reply to `ehigham` is any comment with `user != "ehigham"`, `created_at > last_checked`, whose root comment (`in_reply_to_id` or `id`) belongs to a thread where `ehigham` has an earlier comment — or any comment mentioning `@ehigham`.
- PR reviews (top-level review bodies and review states, including human reviews and bot reviews that flag code issues):
  `gh api "/repos/<repo>/pulls/<n>/reviews?per_page=100" --jq '.[] | select(.submitted_at != null and .submitted_at > "<LAST_CHECKED_ISO>") | {id, user: .user.login, user_type: .user.type, state, submitted_at, html_url, body}'`

## 3. Backup check for open review requests in `hail-is/hail`
```bash
gh pr list --repo hail-is/hail --search "is:open review-requested:ehigham" --json number,title,author,url,updatedAt
```
Compare against `memory/seen.md` so no new review request is missed even if notifications lag.
