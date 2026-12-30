# Project-local Session Pinning Implementation Plan

> **For agentic workers:** Use executing-plans to implement this plan in the current checkout. Steps use checkbox syntax. The user approved in-place native execution without switching branches or committing.

**Goal:** Let a user pin/unpin a conversation to the top of its own project, with refresh persistence and no global pinning.

**Architecture:** Keep pins in the existing browser-local Workspace viewing store, keyed by Workspace id. Stable-partition the existing per-project display order into pinned then ordinary rows without mutating Host membership or the underlying manual/recent order. Existing browser v5 viewing data may omit the additive pins field.

**Tech Stack:** TypeScript, React, declared snapshot stores, CSS Modules, Vitest, assembled Playwright GUI tests.

**Spec:** The Scope section below records the small-change description accepted by the user's development request.

## Scope

- Add Chinese/English Pin to project top and Unpin actions to real, non-blank, non-archived project session rows, plus an accessible pin marker.
- Apply pin priority in both Manual and Last updated modes. Multiple pins retain their relative order from the chosen mode. Unpin restores the ordinary ordering.
- Preserve pins across reloads/remounts, folder folding, and mode changes. Flat and search results do not become globally pinned; Ungrouped and Archived have no pin action.
- A new or recently active ordinary session cannot outrank a pin. Apply priority before the five-row overflow limit.
- Archive hides a pin without losing its status; unarchive restores it. Membership changes cannot transfer pin status to another workspace. Remove state for deleted projects only after the workspace baseline is ready.
- Do not touch conversation logs, backend/RPC contracts, unrelated untracked files, the current branch, or service lifecycle.

## Global Constraints

- Work in /Users/xiaoqin/deepseek-harness; do not commit or start a replacement server.
- Use existing slot/store composition and styling; no new dependency or public client export.
- Preserve existing browser-local view preferences and ordinary session ordering.
- Build the affected client artifact and verify the existing http://127.0.0.1:3080 URL after refresh; no watcher is running.

## Review Focus

- Legacy v5 view data lacks the pins field: hydration and actions must not crash or erase existing preferences.
- Updates/new blank rows and overflow: pinned sessions remain visible at the front.
- Dragging across the pinned boundary cannot demote pins or change pin status.
- Folder deletion/loading and membership changes: pins never leak to another project.
- Archived, flat, search, and blank rows retain their existing semantics.

### Task 1: Store and project-local priority

**Files:** Modify ui-workspace/src/client/stores.ts and tree.ts; test ui-workspace/tests/tree.client.spec.ts and workspace-browser.client.spec.tsx.

- [ ] Add failing tests for the pin action, persistence, legacy view state, independent project keys, and deleted-project cleanup.
- [ ] Add failing UI tests for pin/unpin ordering, recent activity and new sessions, overflow, archive/unarchive, and flat/ungrouped exclusion.
- [ ] Run the focused Vitest cases and record the expected missing-feature failures.
- [ ] Add optional pinnedSessionIdsByWorkspace state and setSessionPinned(workspaceId, sessionId, pinned) action; retain only valid Workspace keys.
- [ ] Apply stable pinned-first partition to real Workspace sessions without rewriting underlying orders.

### Task 2: Menu, indicator, and drag interaction

**Files:** Modify WorkspaceBrowser.tsx, rows/Rows.tsx, rows/Rows.module.css, locales.ts; test rows.client.spec.tsx and workspace-browser.client.spec.tsx.

- [ ] Add failing tests for localized menu labels, accessible marker, no implicit session opening, and pinned/unpinned drag constraints.
- [ ] Add the row action and compact local pin glyph, using existing color tokens.
- [ ] Wire store actions through props; prevent invalid cross-partition reorder commits.
- [ ] Run the whole ui-workspace package suite and relevant lint/type checks.

### Task 3: Assembled verification and delivery

**Files:** Extend apps/web/tests/workspace-management.e2e.ts; update package README pair and an implemented Agent Note.

- [ ] Add a real composed browser test for pin/unpin, project-only ordering, persistence after reload, and a stable user-visible snapshot.
- [ ] Run the focused assembled test and independent code review; resolve material findings.
- [ ] Build ui-workspace and verify its served artifact at the existing GUI URL.
- [ ] Refresh and exercise Pin/Unpin on a real project row; restore test-only changes to browser state.
- [ ] Record commands/results and finish the goal only when the current GUI passes.
