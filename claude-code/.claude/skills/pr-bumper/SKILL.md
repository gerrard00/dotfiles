---
name: pr-bumper
description: Keep Gerrard's open PRs visible in the pod-c code reviews Slack channel. Finds his open, ready-for-review PRs on GitHub (all three Curbwaste repos, or just the current branch's PR), checks whether each has a post from him in the code-reviews channels, reports any that he still needs to post himself, offers to bump stale threads (last comment from him more than 4 business hours old and not in the last 5 channel messages) with a random phrase from phrases.md, and offers to tag reviewers whose approvals went stale after a new push with "Please re-approve". Use when the user says "pr bumper", "/pr-bumper", "bump my prs", "bump the current pr", "bump the pr", or "bump this".
allowed-tools: Bash, Read, Write, AskUserQuestion, mcp__claude_ai_Slack__slack_read_channel, mcp__claude_ai_Slack__slack_read_thread, mcp__claude_ai_Slack__slack_send_message, mcp__claude_ai_Slack__slack_search_channels, mcp__claude_ai_Slack__slack_search_users
---

Keep Gerrard's ready-for-review PRs visible in Slack by bumping threads that have gone quiet. This skill never posts a PR link itself — Slack masks any URL an app posts, which makes every click show a "this link does not come from data in your Slack workspace" warning, so Gerrard posts the initial message by hand. Never bump anything without an explicit yes via AskUserQuestion first.

## Fixed context

- **GitHub org:** `curbsidetechnologies`. Repos: `curbwaste-web`, `curbwaste-apis`, `curbwaste-backend`.
- **Slack channels to search:** `#pod-c-code-reviews` (primary) and `#code-reviews`. Team posts land in either, so existing posts must be searched for in both. Bumps go to whichever channel the PR's post lives in; nothing else is ever sent.
- **Phrases file:** `~/.claude/skills/pr-bumper/phrases.md` (one phrase per line; ignore the header lines and blank lines).

## 0. Resolve Slack IDs (cached)

Slack channel and user IDs are not stored in this repo — resolve them at runtime and cache them.

**Cache file:** `${TMPDIR:-/tmp}/claude-pod-c-ids.json`, shaped:

```json
{
  "self_user_id": "<Slack user ID>",
  "channels": {
    "pod-c-code-reviews": "<channel ID>",
    "code-reviews": "<channel ID>"
  },
  "github_to_slack": {
    "<GitHub login>": "<Slack user ID>"
  }
}
```

Read the cache with `Read` (or `cat` via Bash). A missing file, unparseable JSON, or a missing/empty key is **not an error** — it just means that value has to be resolved. Never fail the skill because of the cache.

Resolve whatever is missing:

- **Channel IDs** — `mcp__claude_ai_Slack__slack_search_channels` with the channel name (`pod-c-code-reviews`, `code-reviews`) as the query; take the ID of the exact name match.
- **Gerrard's own Slack user ID** — get his identity from local machine config rather than hardcoding it: run `git config --global user.name` (fall back to `git config --global user.email` if the name is empty), then pass that value as the query to `mcp__claude_ai_Slack__slack_search_users` and take the single matching user's ID. If neither config value resolves to exactly one user, ask him which account is his rather than guessing.

After resolving, rewrite the whole cache file with `Write` so all known values are persisted for next time. Referred to below as **the resolved channel IDs** and **Gerrard's Slack user ID (resolved above)**.

## 1. Determine mode and collect PRs

**Current-PR mode** — if the request references a single/current PR ("current pr", "this pr", "bump the pr", "bump this"):

- Identify the repo from the CWD directory name. Strip a `-parallel` or `-review` suffix (those are work trees of the same repo). If the CWD is not inside one of the three repos, STOP and ask which repo/PR is meant.
- Run `git branch --show-current`, then:
  `gh pr list --repo curbsidetechnologies/<repo> --head <branch> --state open --json number,title,url,isDraft,createdAt,author,reviews`
- If there is no open PR for the branch, report that and stop. Do NOT apply the two-week or draft filters in this mode — the user pointed at this PR explicitly; just note it if the PR is a draft.

**All-repos mode** — otherwise, for each of the three repos run:

```
gh pr list --repo curbsidetechnologies/<repo> --author @me --state open --json number,title,url,isDraft,createdAt,author,reviews
```

Keep PRs where `isDraft` is false. The two-week window is applied after step 2, because it depends on the Slack post date.

## 2. Find existing posts in Slack

For each of the two resolved channel IDs (`#pod-c-code-reviews` and `#code-reviews`), read the last 14 days of messages with `slack_read_channel` (page with the cursor until messages are older than 14 days). For each PR, look for a **top-level message from Gerrard's Slack user ID (resolved above)** whose text contains the PR URL. Match loosely: Slack stores links as `<url>` or `<url|text>`, and a trailing slash or query string may differ — match on `github.com/curbsidetechnologies/<repo>/pull/<number>`.

Classify each PR as:

- **Posted** — a matching message from Gerrard exists (in either channel). Record its channel, `ts`, and whether it has replies.
- **Not posted** — no matching message from Gerrard in either channel. (A post from someone else does not count.)

**Two-week window (all-repos mode only):** a PR's effective date is the later of its `createdAt` and its most recent matching post from Gerrard (or just `createdAt` if not posted). Keep PRs whose effective date is within the last 14 days and drop the rest. If nothing survives, report "no open ready-for-review PRs created or posted in the last two weeks" and stop.

## 3. Not-posted PRs → report only

**Never post a PR link.** If any PRs are unposted, just list them in the summary as needing a manual post — title, number, repo, and URL — so Gerrard can paste them into `#pod-c-code-reviews` himself. Do not offer to post them, and do not ask.

## 4. Posted PRs → check stale approvals and stale threads, then offer actions

### 4a. Read the thread

For each posted PR, read its thread with `slack_read_thread` (channel + the post's `ts`). If the PR has more than one matching post from Gerrard (in either channel, or a repost), read every one of those threads. Steps 4b and 4c both use these threads.

### 4b. Stale approvals

The repos dismiss approvals when a new commit is pushed; a dismissed review shows up in the PR's `reviews` with state `DISMISSED`. For each posted PR, group its `reviews` by `author.login`, ignore `COMMENTED` reviews, and take each reviewer's latest remaining review (by `submittedAt`). If that review is `DISMISSED`, the reviewer needs to re-approve. A reviewer who approved again after the dismissal is not included. Skip Gerrard's own login.

Map each stale approver's GitHub login to a Slack user ID:

- Use `github_to_slack` from the cache if present.
- Otherwise get their display name with `gh api users/<login> --jq .name` (fall back to the login if the name is empty), search for it with `mcp__claude_ai_Slack__slack_search_users`, and take the single matching user's ID. If the full name returns no one (GitHub names can be misspelled, e.g. "Sulivan"), search again with the last name, then the first name, and take the first search that returns exactly one user. If it doesn't resolve to exactly one user, ask Gerrard which Slack user it is rather than guessing.
- Write new mappings back to the cache file.

**Tag each person at most once per PR.** In the PR's threads (from 4a), find every message from Gerrard's Slack user ID that contains `Please re-approve`; every `<@U…>` mention in those messages is someone already asked on this PR. Drop those people from the PR's stale approvers, even if their approval went stale again after a later push. Record the dropped names for the summary. If no stale approvers remain, the PR is treated as having none.

### 4c. Stale threads

A thread is stale only when both checks below pass.

**Business-hours age.** Using the threads from 4a, find the **latest message from Gerrard's Slack user ID (resolved above)** across them; the root post counts if he has no replies. Measure its age in business hours only: count time between 9:00 and 18:00 US Eastern, Monday to Friday (no holiday calendar), and ignore all other time. If that business-hours age is **more than 4 hours**, this check passes. For example, a post at 17:26 Wednesday has 1h20m of business-hours age at 9:44 Thursday.

**Not near the top of the channel.** Read the 5 newest top-level messages in the channel the PR's post lives in (`slack_read_channel` with `limit: 5`). If any of them is the PR's root post or one of Gerrard's thread replies on that PR (bumps and re-approve requests are sent with `reply_broadcast`, so they also appear at the top level; match on the thread a broadcast reply belongs to, or the same `ts` as a reply in the threads from 4a), this check fails.

### 4d. Offer actions

A PR with stale approvers (after the once-per-PR filter in 4b) gets a re-approve offer regardless of thread staleness (neither 4c check applies to it). A re-approve message also serves as a bump, so a PR that has stale approvers is never offered a phrase bump as well.

If there is anything to offer, use one AskUserQuestion (multiSelect) listing each re-approve request by PR title with the reviewers it would tag, then each stale-thread bump by PR title with how many business hours ago his last message was, plus an option to do all. Nothing is sent without his selection.

For each re-approve request the user approves, send one message: `slack_send_message` with `channel_id` = the channel the post lives in, `thread_ts` = the root post's `ts`, `reply_broadcast: true`, and `message` = the Slack mentions of all stale approvers on that PR followed by `Please re-approve`, e.g. `<@U123> <@U456> Please re-approve`.

For each bump the user approves:

- Pick a random phrase from the phrases file:
  ```
  grep -v '^#' ~/.claude/skills/pr-bumper/phrases.md | grep -v '^$' | sort -R | head -1
  ```
  Draw a fresh phrase for each bump so multiple bumps in one run vary.
- Send it as a thread reply that also posts to the channel: `slack_send_message` with `channel_id` = the channel the post lives in, `thread_ts` = the root post's `ts`, `reply_broadcast: true`, and `message` = the phrase verbatim.

Threads that fail a 4c check get no bump offer. In the summary, mention them as "recently active" (4 business hours or less) or "still near the top of the channel" (in the last 5 messages).

## 5. Summary

Finish with a short per-PR summary: needs a manual post / re-approval requested (with who was tagged) / already asked to re-approve, not re-tagged (with who) / bumped now / already posted and recently active / still near the top of the channel / user declined. Include the Slack message links returned by `slack_send_message` for any messages sent.
