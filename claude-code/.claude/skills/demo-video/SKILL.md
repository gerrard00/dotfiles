---
name: demo-video
description: Record a sprint demo video of a finished Jira ticket entirely with Claude. Claude drives the real web app through Chrome DevTools with a self-running in-page script, records it with the DevTools screencast, records the same flow against the pre-fix code on a local branch, and joins both into one before/after MP4 with blue-and-yellow title cards. Use when the user says "make a demo video", "record a demo of PC-123", "demo video for this ticket", "before and after video", "/demo-video", or asks what finished work is worth demoing this sprint.
---

Produce a before/after demo video for one ticket. Everything lands in `~/notes/<TICKET>/demo/`.
Claude records the video itself: never hand the user a click-script to record by hand unless they ask.

## 0. Pick the ticket (only if the user asks what to demo)

- Jira: `assignee = currentUser() AND sprint in openSprints()`; Done / In Production / Ready for Testing
  items are candidates. Cross-check merged PRs with `gh pr list --author @me --state merged` in each repo.
- Rank by what is visible in the UI. One summary line per candidate, then stop.

## 1. Learn the repro before touching the browser

- Read `~/notes/<TICKET>.md` and `~/notes/<TICKET>/` (look for `before/README.md` and `after/README.md`).
  They hold the company, hauler, record ids, click path, and **at which step the bug becomes visible**.
- The demo must run long enough to show the bug. If the user asks for a cut point, check what the old
  code shows at that moment; if before and after look identical there, say so before cutting.
- Find the fix PR and its merge commit: `gh pr view <n> --json mergeCommit`. Grep the diff for
  LaunchDarkly / `_enabled` flags. No flag means the "before" run needs old code (step 6).

## 2. Browser setup

- Chrome DevTools MCP drives its own Chrome (`--user-data-dir=~/.cache/chrome-devtools-mcp/...`).
  If it must be restarted, kill **only** that PID (`ps` and check for that user-data-dir). Never kill
  the user's main Chrome.
- The user logs in; Claude never types credentials. Pick the company/hauler from the notes; on local
  that may mean Super Admin > company > Company Users > Impersonate.
- `resize_page` to 1920x1080. The real viewport comes out about 1920x941 at DPR 2 (3840x1882 video).
- Open pages **through the UI**, not by deep link, when the page depends on router state passed from the
  previous page (a deep-linked editor can load half its data and then fail to save).

## 3. Write the self-driving script

Copy `driver-template.js` from this skill folder to `~/notes/<TICKET>/demo/demo-driver.js` and fill in
`run()`. Rules that each cost a retake:

- **One in-page script, fire-and-forget.** It returns at once and runs the whole flow with timed
  pauses, so the recording has no model latency. It signals the end with `sessionStorage.demoDone`
  (`'1'` or `'error: ...'`); poll that from a second `evaluate_script`.
- **Never reload mid-script.** A reload kills the script, and `navigate_page`'s `initScript` applies to
  that one navigation only. Use in-app navigation (sidebar, back arrow, the app's own redirect after
  save) so the SPA keeps the script alive.
- **Pass the script inline** (`evaluate_script`, `format: "script"`). `sourcePath` and screenshot
  `filePath` outside the MCP's workspace roots are rejected; take screenshots without `filePath` and copy
  from the path the result reports.
- **Keep everything on screen.** Scroll the row being edited to the center before acting.
  Virtualized lists only render nearby rows: scroll the list until the row exists. Scroll containers
  that wrap the router outlet keep their `scrollTop` across routes, so reset them after navigating or
  the next page looks blank.
- **MUI quirks:** `Select` opens on `mousedown`, not `click`; row action icons need `mouseover` first.
- Wait on conditions (`until(...)`), then hold 2-4 s on each beat a viewer must read.

## 4. Data between takes

- Each take changes data. Reset by running the same script with FROM/TO swapped, unrecorded; that also
  rehearses the script.
- Local DB rows may be edited directly to set a start state. Check table and column names against the
  schema first, scope every update by id, and report what changed.

## 5. Record and review the "after" take

1. `screencast_start` (note the output path), run the script, poll `demoDone`, `screencast_stop`.
2. Copy the raw MP4 to `demo/raw-after.mp4`.
3. Review before showing anyone: build a contact sheet (see `assemble.md`) and look for blank panels,
   off-screen rows, menus floating over nothing, and a long idle tail. Retake if any beat is wrong.

## 6. Record the "before" take on old code

- Confirm the target worktree is clean (`git status`) and note its current HEAD for the user.
- `git switch -c demo-<TICKET>-before <merge-commit>^`. A branch name cannot nest under an existing
  branch (`demo/...` fails if a branch `demo` exists). If a switch fails, check
  `git diff --cached --stat <target>` before doing anything else.
- The dev server can die when thousands of files change; restart it in the background and wait for
  "Compiled".
- The script's ending usually differs (the old code may have deleted the thing the after-take
  reopens). Add a branch for it rather than letting the script time out.

## 7. Assemble

Follow `assemble.md`: title card, "Before the fix", before clip, "After the fix", after clip, 0.5 s
fades, H.264 at 1920 wide. Output `~/notes/<TICKET>/demo/<TICKET>-<slug>-before-after.mp4`.

## 8. Report

Lead with the video path and what each half shows. Then list the state left behind: the branch and how
to return (`git switch --detach <old HEAD>`), any dev server left running, local DB rows changed, and
the shared-environment data the takes changed (alpha). Mention any visible difference between the two
halves (different environment, different stop counts).
