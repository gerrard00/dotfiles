---
name: curbweb-pr
description: Create a draft GitHub PR for a Curbwaste repo. Extracts the Jira ticket from the branch name, fills the repo's PR template (JIRA link, Summary with a concise blurb + bullet list of meaningful changes, a Test Plan sourced from ~/notes or a canned default, and a Screenshots section when ~/notes has screenshots for the ticket, inserted into the PR description through the browser after the PR exists), then checks that every behavioral change is behind a LaunchDarkly feature flag and stops for confirmation if any is not, before opening a draft PR with `gh`. Use when the user says "create a PR", "open a draft PR", "curbweb pr", or "/curbweb-pr".
allowed-tools: Bash, Read, Glob, Grep, Write, mcp__plugin_chrome-devtools-mcp_chrome-devtools__new_page, mcp__plugin_chrome-devtools-mcp_chrome-devtools__navigate_page, mcp__plugin_chrome-devtools-mcp_chrome-devtools__list_pages, mcp__plugin_chrome-devtools-mcp_chrome-devtools__take_snapshot, mcp__plugin_chrome-devtools-mcp_chrome-devtools__click, mcp__plugin_chrome-devtools-mcp_chrome-devtools__evaluate_script, mcp__plugin_chrome-devtools-mcp_chrome-devtools__upload_file
---

Create a draft GitHub PR for the current Curbwaste repository. Run every git/gh command from inside the target repo (use `git -C <repo>` or `cd` there first). Do not push or open the PR until the confirmation steps below are satisfied.

## 1. Establish context

Run these in the current repo:

- Current branch: `git branch --show-current`
- Repo root: `git rev-parse --show-toplevel`
- Base/default branch: `git symbolic-ref refs/remotes/origin/HEAD` (strip `refs/remotes/origin/` — usually `master`). If it errors, fall back to `master`.

If the working directory is not a git repo, tell the user to run the skill from inside the target repo (e.g. `~/projects/curbwaste-web`) and stop.

## 2. Extract the Jira ticket

From the branch name, match the first `[a-z]+-[0-9]+` segment. This deliberately skips the type prefix — for `feat-pc-123-some-feature-name` the match is `pc-123` (the `feat` prefix has no digits after it).

- Ticket key: uppercase the match → `PC-123`.
- Jira URL: `https://curbwaste.atlassian.net/browse/PC-123`.

If no match is found, ask the user for the ticket key rather than guessing.

## 3. Load the PR template

Read `<repo-root>/.github/PULL_REQUEST_TEMPLATE.md`. All Curbwaste repos currently use the same three-section template:

```
### JIRA Ticket
Link to JIRA ticket.

### Summary
Provide an itemized list of the changes you made in this pull request.

### Test Plan
Include the testing steps used to verify the changes, written in the past tense.
```

Use the template you actually read (do not hardcode it) so section names/order stay correct if a repo diverges.

## 4. Fill the JIRA Ticket section

Replace the placeholder line `Link to JIRA ticket.` with a markdown link:

```
[PC-123](https://curbwaste.atlassian.net/browse/PC-123)
```

The body must contain a URL literally matching `https://curbwaste.atlassian.net/browse/[A-Z]+-\d+` (the markdown link above satisfies this) or the PR check fails.

## 5. Draft the Summary — then pause for edits

Look at what actually changed: `git diff <base>...HEAD --stat` and `git diff <base>...HEAD` (read the diff, not just names). Then write:

- A **concise summary of no more than four sentences** describing what the PR does and why. It must contain **at least 5 words** (the PR check fails otherwise).
- A **bullet list of the meaningful changes**. Keep it focused, not exhaustive. Do **not** list test changes, formatting/lint churn, or trivial mechanical edits.

At the same time, discover screenshots for the ticket and draft the Screenshots section (see step 7). Present the drafted summary + bullets **and** the drafted screenshot list (titles **and captions**, in order) to the user and **stop for their review/edits** before assembling the rest of the body. Incorporate any changes they make — including dropping screenshots that don't belong in the PR (e.g. debugging evidence) or renaming titles.

## 6. Fill the Test Plan section

Check `~/notes` for a testing note tied to the ticket (glob `~/notes/*PC-123*`, and search note contents for the ticket key or the branch's feature area). Then ask the user which they want:

1. **A specific plan based on the testing notes** — if a relevant note exists, offer to build the Test Plan steps from it (written in past tense).
2. **The canned default:**
   ```
   * Ran associated unit tests.

   * Ran associated E2e tests.
   ```

Use whichever the user picks. The Test Plan must have **at least 2 bullet points** (the canned default has two) — the PR check fails otherwise. If no testing note exists, still offer the canned default.

**No fragile details.** Never write test counts ("208 unit tests"), suite counts, run durations, or anything else that goes stale the moment a test is added, removed or reshuffled during review. Describe what the tests cover in behavioral terms instead ("covering the flag off path and the no delivery case"). The same goes for automated test bullets that name a path no remaining test exercises: when tests change after the PR is opened, re-read the Test Plan and fix any bullet that no longer holds.

## 7. Add a Screenshots section — only if screenshots exist

Screenshots for a ticket live in `~/notes` in one of two layouts. Check both (case-insensitive extensions `png`, `jpg`, `jpeg`, `gif`, `webp`):

1. Per-ticket directory: `~/notes/PC-123/*.png`
2. Flat files prefixed with the lowercase key: `~/notes/pc-123-*.png`

If **no** screenshots are found, skip this step entirely — the body keeps its three template sections and no Screenshots section is added.

If screenshots exist:

- **Order** them by numeric filename prefix when present (`02-orders.png` → 2); otherwise by file modification time, oldest first.
- **Title** each one by humanizing its filename: strip any numeric prefix, ticket-key prefix, and extension; hyphens → spaces; sentence-case the result. Example: `verify-modal-testdriver2-configured.png` → `Verify modal testdriver2 configured`. The title is a locator, nothing more.
- **Caption** each one with a single line under the title saying **what to look at in that image**. A humanized filename alone is not a caption: "Edit Driver modal, before" tells a reviewer which picture it is but not what is wrong with it, so they have to re-derive the defect from the Summary and then hunt for it in a full-page screenshot. Name the thing that changed, and where. For a before/after pair the two captions mirror each other, so the difference is readable without flipping between images. A combined frame carrying several defects must list all of them in its caption.
- **Render** a `### Screenshots` section appended after the Test Plan section. Each screenshot gets a `####` title, then the caption line, then an HTML comment with its order number and filename:

  ```markdown
  ### Screenshots

  #### Edit Driver modal, before
  `10:00 am` wraps onto two lines in the Mon cell, the cell arrows are thin outline chevrons, and the Copy To chips are squat rectangles.
  <!-- screenshot 1: 00-modal-overview-before.png -->

  #### Edit Driver modal, after
  `10:00 am` sits on one line, the arrows are filled triangles, and the chips are square at 40 x 40.
  <!-- screenshot 2: 00-modal-overview-after.png -->
  ```

  Step 11 inserts each image directly after its marker, so the rendered order is title, caption, image.

The comments mark where each image goes once the PR exists (`gh` cannot upload local images into the body). Step 11 fills them in. The drafted list is presented for review during the step 5 pause; only screenshots the user kept make it into the body.

## 8. Compose the PR title — obey the repo's enforced format

Each repo enforces its own title format in `.github/workflows/pull-request-check.yaml` (the "Check PR title format" step). **Read that file first** and build a title that satisfies the `PATTERN` it defines — do not assume a fixed format.

Gather the pieces from the branch name (no network call):

- **type**: the leading branch prefix — `feat`, `fix`, `chore`, `docs`, `refactor`, `test`, `build`, `ci`, `perf`, `style`, `revert`. Normalize to what the pattern allows: `feature` → `feat`; `bugfix`/`hotfix` → `fix` (unless the pattern lists `hotfix`/`feature` explicitly, in which case keep it).
- **ticket**: the uppercase key from step 2, e.g. `PC-123`.
- **subject**: the remaining branch words (hyphens → spaces), lowercase. Must be **at least 10 characters**; if the branch slug is too short, expand it using the drafted summary so it's descriptive.

Then match the repo's pattern. The ticket-prefix allowlist **differs per repo** — take it from the file you just read, not from the examples below.

- **Conventional style** — `curbwaste-web`, `curbwaste-backend`, `curbwaste-apis`. Pattern shape:
  `^(feat|fix|chore|docs|refactor|test|build|ci|perf|style|revert)(\([a-z0-9-]+\))?!?: (CW|PA|PB|PC|PP|CP|RCI|AI)-[0-9]+ .{10,}$`
  → `feat: PC-123 some feature name`
  (type first, colon-space, then `TICKET-### subject` — note the **space**, not a colon, between ticket and subject). The optional scope is a real lowercase-slug group, e.g. `feat(dispatch): PC-123 …`. `curbwaste-apis` and `curbwaste-backend` allow `AI`; `curbwaste-web` does **not**.

- **Bracketed style — legacy, weighworks only** (`weighworks.v2-backend`, `weighworks.v2-frontend`). Pattern:
  `^\[(hotfix|fix|feature|feat|chore)\] (CP)-[0-9]+ .{10,}$`
  → `[feat] CP-123 some feature name`. Note the allowlist is **`CP` only** here, and these workflows inline the regex in the `grep -qP` with no `PATTERN=` variable.

- **No title-check workflow** (`curbwaste-api-gateway`, `curbwaste-background-jobs`, `curbwaste-quickbooks-service`, `curbwaste.driver.app`, `curbwaste-mono`, `curbwaste-qa`): default to the conventional style above.

**`curbwaste-apis` used to be the bracketed example** — it moved to conventional in a shared commit and PR conventions change. Don't reintroduce `[feat]` for it. Repos migrate, which is why this step opens by telling you to read the workflow.

Verify the finished title against the repo's own regex before proceeding — the PR check fails otherwise. This extracts the pattern in either shape (a `PATTERN=` variable, or the regex inlined in the `grep -qP`) and matches with `perl`:

```bash
WF=<repo-root>/.github/workflows/pull-request-check.yaml
TITLE='feat: PC-123 some feature name'
PATTERN=$(sed -n "s/^ *PATTERN='\(.*\)'$/\1/p" "$WF")
[ -n "$PATTERN" ] || PATTERN=$(sed -n "s/.*grep -qP '\(.*\)'.*/\1/p" "$WF")
TITLE="$TITLE" PATTERN="$PATTERN" perl -e 'exit($ENV{TITLE} =~ /$ENV{PATTERN}/ ? 0 : 1)' \
  && echo OK || echo FAILS
```

Use `perl`, **not** `grep -P` — CI runs GNU grep on `ubuntu-latest`, but macOS ships BSD grep, which has no `-P` and errors with `invalid option -- P`. That failure looks like a rejected title. `grep -E` happens to work on both current patterns but would break on any PCRE-only construct added later.

## 9. Feature flag gate — nothing is pushed or created until this passes

All code should ship behind a LaunchDarkly feature flag so it can be killed if it fails. This step runs **before** the push and before `gh pr create`. It is not advisory: if any behavioral change in the diff is not flag-gated, stop and do not push, do not create the PR, and do not tell the user the PR is OK to mark ready for review.

Audit `git diff <base>...HEAD`:

- Identify every new or changed **behavioral** code path. Ignore tests, type-only changes, formatting and lint churn, comments, and dependency bumps.
- For each, determine whether it is reachable only when a flag is on. The flag key literal must be checked at the site itself (or in the immediately enclosing guard) — a derived boolean, a wrapper helper, or a flag checked in some other module does not count as verified unless you actually read that code and confirmed the gating.
- Name the flag key(s) found, and list every path that executes regardless of flag state.

Report the result as an explicit list: each unflagged path with its `file:line` and one line on what it does when the flag is off.

If **everything** is gated, say so, name the flag key(s), and continue to step 10.

If **anything** is ungated, present the list and ask the user, in this run, whether the missing flag is acceptable. Wait for their answer.

- A confirmation is valid **only for this run**. Never carry one forward — not from earlier in the session, not from a previous PR on the same branch, not from a note, not from the ticket, not from a general policy the user stated before. If the check runs again, ask again, even if they just approved the same path a minute ago.
- Do not pre-judge the answer or argue the case for proceeding. Report what is ungated and ask.
- If the user does not clearly confirm, stop. Leave the branch unpushed and no PR created.

## 10. Confirm the full body, then push + create

1. Write the assembled body to a temp file (e.g. `/tmp/curbweb-pr-body.md`).
2. Show the user the final **title** and **body** for approval.
3. Check whether the branch is on origin: `git ls-remote --heads origin <branch>`. If it is **not** pushed, **ask the user before** running `git push -u origin <branch>`.
4. Create the draft PR:
   ```
   gh pr create --draft --base <base> --title "<title>" --body-file /tmp/curbweb-pr-body.md
   ```
5. Report the PR URL that `gh` returns.

## 11. Insert the screenshots into the description

Only if the body has `<!-- screenshot N: ... -->` markers. This runs after the PR exists,
using Chrome DevTools MCP. It replaces the old "paste them yourself" instruction.

**Stay in the description field.** Everything below happens in the PR description editor.
Do **not** use the comment composer, not even as scratch space to mint attachment URLs:
anything landing there is one click from a public post, and switching fields needs the
user's say-so first. If the description route is blocked, ask rather than reaching for
another field.

**The clipboard route does not work from here.** `Meta+v` dispatched through
`press_key` is a synthetic key event, so Chrome never reads the real macOS clipboard and
nothing pastes. `copy-image-to-clipboard` still works, but only the user can press Cmd+V.
Do not spend turns on it; use the uploader below.

Procedure:

1. **Check the browser session.** Navigate to the PR URL. A private repo rendering
   "Page not found" means the MCP's Chrome profile has no GitHub session, which is
   separate from the user's everyday browser. Ask the user to sign in (GitHub, including
   SSO for `curbsidetechnologies`), and say explicitly that it is GitHub rather than Jira.
   Mention that the window may not be the one in front of them.
2. **Stage the images inside the workspace root.** `upload_file` refuses paths outside it,
   so `~/notes/<KEY>/*.png` cannot be uploaded directly. Copy the chosen files to
   `<repo>/.e2e-tmp/<key>-upload/` and upload from there. Delete that directory afterwards.
3. **Open the description editor.** The description's own kebab is the `Show options`
   button on the first timeline comment; its menu has `Edit`. Once open, the textarea's id
   looks like `issue-<number>-body`, and its toolbar carries its own `Attach files` button
   backed by file input `fc-issue-<number>-body`. Take a snapshot with `take_snapshot`
   writing to `filePath` (the page is far too big to read inline) and grep it for the uid:
   there are two `Attach files` buttons on the page and you want the one that appears
   **before** the `Comment body` textbox and the `Update comment` button, not the comment
   composer's.
4. **Read the current body before changing it.** The Atlassian bot edits the description
   shortly after creation, appending a `[PC-NNNN]: https://...atlOrigin=...` link
   reference. Preserve it, and keep the plain Jira URL, or the PR check fails.
5. **Upload one file at a time, caret-positioned.** For each marker in order: set the
   caret immediately after the marker comment, then upload that single file through the
   description's `Attach files` uid. GitHub inserts the `<img>` at the caret, so each
   image lands under its own heading.

   ```js
   const ta = document.getElementById('issue-<number>-body');
   const marker = '<!-- screenshot 1: 00-overview-before.png -->';
   const pos = ta.value.indexOf(marker) + marker.length;
   ta.focus(); ta.setSelectionRange(pos, pos);
   ```

   Re-find the marker by string every time; offsets shift as images are inserted. Between
   uploads, poll the textarea until the expected number of
   `user-attachments/assets` URLs is present and no `Uploading` placeholder remains.
6. **Verify before saving**, in the textarea: every marker is followed by an `<img>` whose
   `alt` matches that marker's filename, the count is right, and the Jira URL and
   `atlOrigin` reference both survive.
7. **Save** with the `Update comment` button, then verify through the API rather than the
   DOM, since the rendered images lazy-load and a DOM query right after saving reports
   zero:

   ```
   gh pr view <number> --json body -q .body
   ```

If `upload_file` is denied by the permission classifier, say so and ask the user to
approve it. Do not retry it repeatedly and do not route around it.

Note for the user afterwards: uploaded attachments are permanent on GitHub's CDN and
cannot be deleted, so any image uploaded by mistake stays there unreferenced.

## Notes

- Never open the PR or push without the confirmations in steps 5, 9 and 10.
- The step 9 feature flag gate is never skipped and never satisfied by a past confirmation.
- Keep the Summary tight — four sentences max, meaningful bullets only.
- If `gh` reports a PR already exists for the branch, surface that instead of forcing a new one.
- Screenshots go in through the description editor only (step 11); never the comment composer.
- Every screenshot carries a caption saying what to look at; a humanized filename is a locator, not a caption.
