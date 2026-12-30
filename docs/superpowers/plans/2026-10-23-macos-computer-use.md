# macOS Computer Use Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans or superpowers:subagent-driven-development to implement this plan task-by-task.

**Goal:** Give DSH general macOS desktop observation and input tools, with configurable application access, and verify them by sending `Hello, Claude!` in the user's existing DuckDuckGo window.

**Architecture:** Add a complete computer-use capability: service definition, local macOS provider, and model-facing consumer. A managed native Swift helper uses AppKit, ApplicationServices and ScreenCaptureKit; existing attachment storage persists screenshots before tool results enter session history. No agent-loop changes and no dependence on Codex private binaries.

**Tech Stack:** Existing TypeScript/Cordis infrastructure, Swift, macOS 14+, managed subprocess runtime, attachment service, Vitest. The development machine is macOS 15.3.1 arm64; the running GUI is the built CLI at `http://127.0.0.1:3080`.

**Spec:** The following approved scope records the user's chat approval.

## Approved scope

General desktop control, not a DuckDuckGo-specific adapter: inspect running applications and displays, activate applications, capture screenshots, move/click/drag the mouse, scroll, type Unicode text, and send keyboard shortcuts. Authorize applications by bundle ID through deployment configuration. DuckDuckGo/Claude is the first acceptance scenario, not an application whitelist. Support other ordinary applications without adding per-application code; do not promise compatibility with every app, protected surface, or input method.

The user manually grants Screen Recording and Accessibility permissions. Missing permissions return actionable diagnostics and never trigger automatic repeated prompts. Do not access stored browser credentials or reuse private ChatGPT/Codex helper binaries. Login, CAPTCHA and password entry remain with the user.

## Global constraints

- Preserve existing checkout changes and profile configuration; do not commit, push, or replace the running server without explicit permission.
- Follow the existing service/provider/consumer architecture and effect-scoped registration. Read the package, testing, documentation and native build conventions before editing their respective files.
- Desktop capability is opt-in, never enabled in shipped base defaults. The local profile explicitly chooses broad access because the user requested general application support.
- `defaultAppAccess: 'allow' | 'deny'`, `apps: Record<string, 'allow' | 'deny'>`, and `allowDesktopCapture: boolean` are explicit deployment fields. An exact bundle ID override wins. No silent broad-access fallback.
- App-scoped observations filter to the authorized app. Full-display capture requires explicit desktop-capture permission because it can reveal other apps. Explain this in the README.
- Enforce access within the provider before calling the helper and within the helper using provider-supplied trusted policy; do not rely on tool description or argument filtering. A native process may still be called by other local software: this is not an OS security sandbox.
- Input checks the actual target PID and frontmost app immediately before dispatch. Refuse lost-focus, wrong-window and out-of-bounds input. Document the residual focus race and the fact that keyboard shortcuts can invoke OS or other-app behavior; bundle ID checks do not create perfect cross-app isolation.
- Serialize desktop operations across all agents sharing the provider. In addition use a host-wide lock so separate DSH processes cannot interleave helper gestures; caller cancellation interrupts queued work and cleans up pressed modifiers/buttons in `defer`.
- Screenshot coordinates describe the returned image and include an explicit transform to global macOS logical points. Preserve display origins, Retina scaling and window bounds; never infer a 1:1 pixel ratio.
- Screenshots enter durable attachment storage before being returned; refuse visual observation when the calling model route cannot consume images. Tool cards use generic render intent, existing image rendering and no new client plugin.
- Every duration, output cap and capture size limit is validated provider configuration. Use scrubbed subprocess environments, private temporary storage, bounded IPC and cancellation with awaited process termination.

## Review focus

1. Focus changes between observing and acting: refuse a stale observation rather than typing into a different application.
2. Retina/multiple displays with negative origins: translate image coordinates correctly and reject points outside the observed target.
3. Permission denied, desktop locked, secure input, hidden/minimized or closed target: report a concrete failure, not successful event delivery or a black screenshot.
4. Concurrent agents, cancelled drags and held shortcuts: serialize and release input state even after a failing operation.
5. Installation and upgrades: a stable helper path/identity and explicit manual reauthorization must survive package rebuilds without claiming TCC permission is guaranteed.

## File structure

- Create `packages/computer-use/computer-use/`: `package.json`, `tsconfig.json`, `README.md`, `src/index.ts`, `src/types.ts`, `src/invariant.ts`, and `tests/`. Owns the abstract `ComputerUseRuntime`, branded observation IDs and request/result types.
- Create `packages/computer-use/computer-use-macos/`: matching package files plus `src/helper.ts`, `src/policy.ts`, `src/coordinates.ts`, `native/ComputerUse.swift`, `scripts/build-helper.mjs`, and `tests/`. Owns native operations, validated configuration and lifecycle.
- Create `packages/computer-use/tool-computer-use/`: matching package files plus `src/schemas.ts`, `src/screenshot.ts`, and `tests/`. Owns tool schemas, attachment commits and generic card projections.
- Create `examples/computer-use/cordis.yml`, `examples/computer-use/tests/computer-use.snapshot.ts`, and deterministic fixtures; use the real Loader composition with only the native OS boundary replaced.
- Modify the owning host compiler aggregate, workspace path references, snapshot example manifest, build asset rules and resolver manifests required by the package cookbook. Update lockfile through the package manager, not manual edits.
- Add an Agent Note under `.agents/notes/` following that subtree's naming rules, and a computer-use reference under `docs/subsystems/`; update generated catalogs only through their generators.
- Modify the local Web profile patch only after tests and build; inspect its exact package loading mechanism and back up the original first. Do not overwrite unrelated plugin rows.

## Task 1: Native desktop execution and permission checks

**Files:** The service and macOS-provider packages above, including their native helper, tests, manifests, README and invariant modules.

**Interfaces:** `ComputerUseRuntime.status(signal)`, `listApps(signal)`, `observe(request, signal)` and `act(request, signal)`; all return promises of the named result types in `src/types.ts`. `ObserveRequest` is a tagged app-window or display capture. `ActRequest` is a tagged activate, move, click, drag, scroll, type or key operation, with required target bundle ID for app input. `observe` produces a branded `observationId`, target PID/window ID, image bytes and image-to-screen transform; pointer input must reference the matching observation. Activation returns target identity but does not invent an observation.

- [ ] Write failing provider tests for deny/default-allow/explicit-deny, direct service-call denial, stale PID/window, no image-capable caller admission, negative-origin coordinate transforms, Retina scaling, invalid coordinates, cancellation and simultaneous actions. Admission based on model capabilities belongs in the consumer; provider tests verify rejected calls do not reach native execution.
- [ ] Run focused tests and confirm the failures are caused by missing behavior, not infrastructure.
- [ ] Implement the service and provider with bounded, versioned JSON IPC over stdin/stdout; no shell interpolation and no model-controlled executable paths or helper output paths. Validate the subprocess JSON result at the process boundary.
- [ ] Implement the Swift helper using ScreenCaptureKit capture, NSWorkspace application discovery/activation and CGEvent input. Use Unicode keyboard events, not clipboard mutation. Observe and confirm activation instead of fixed sleeps; inspect target before each input segment. Refuse secure-input and unsupported operation states rather than silently continuing.
- [ ] Build a stable native helper artifact with an identifiable permission owner; document exactly which process macOS asks the user to authorize. Keep the helper outside a sandbox bypass path and do not import private product binaries.
- [ ] Include a real-helper test executable covering pure native coordinate/policy parsing and input cleanup logic without posting desktop events. OS permission and event-delivery checks remain an explicit opt-in smoke, not a CI side effect.
- [ ] Run native compile/tests and focused TypeScript tests. Confirm provider disposal joins running helper work, lock release happens on error, and HMR unregisters the provider.

## Task 2: Model tools, screenshots and assembled coverage

**Files:** The tool package and runnable example above, reference documentation, Agent Note, host references and required build/resolver manifests.

**Interfaces:** Tools `computer_status`, `computer_list_apps`, `computer_screenshot` and `computer_action`. The action tool exposes only the tagged operations implemented by Task 1. Screenshot output includes a durable image attachment ref, observation ID, app/display identity and coordinate metadata. Action output distinguishes input dispatch from verified application effects; it never asserts a message was sent without subsequent observation.

- [ ] Write failing tests for tool schemas, image-route refusal before capture, screenshot attachment persistence before result publication, structured errors, generic render intent and tool unregistration after disposal.
- [ ] Run tests and confirm expected behavioral failures.
- [ ] Implement schemas and tools with `defineTool`; declare operations non-concurrency-safe in addition to provider serialization. Use existing attachment and model-route services, not private imports from `tool-fs`.
- [ ] Add real Loader composition tests with the native helper boundary faked. Add deterministic keyless snapshots for status, image observation, action and policy denial. Assert durable image replay and that direct service calls enforce the same policy. No real desktop capture in ordinary tests.
- [ ] Document configuration, permission setup/revocation, screenshot privacy, focus races, supported operations, protected-surface limitations, cancellation, Model Experience and explicit opt-in activation.
- [ ] Run focused package tests, the new snapshot, affected compiler/build checks and relevant package/documentation gates. Use `PATH=/opt/homebrew/bin:$PATH` because the initial session shell does not expose Node/pnpm. Report only checks actually run.

## Task 3: Install into the existing GUI and live acceptance

**Files:** Built helper/provider/tool artifacts and the user's existing Web profile patch, with a timestamped backup. No Web UI source changes are expected.

- [ ] Inspect the existing profile patch and loader mechanism. Register the three packages in the local deployment without modifying base defaults or replacing existing plugins. Explicitly select broad app access and full desktop capture for this installation.
- [ ] Verify focused tests/build before activation. Determine whether backend plugin changes can load safely; if a host restart is required, ask first because this GUI owns the current conversation. Never start a replacement Web server.
- [ ] Verify the existing `http://127.0.0.1:3080` after refresh. No `dev:web` watcher was seen during inspection, so do not promise client HMR. Build affected Web artifacts if any Web shell/plain client packages change.
- [ ] Run `computer_status`; if macOS permissions are missing, explain the exact System Settings entries and pause for the user to grant them. Disabled harness approval prompts do not grant or bypass macOS permissions.
- [ ] Observe running apps, find DuckDuckGo's actual bundle ID, capture its existing window, activate it, locate the Claude input visually and send exactly `Hello, Claude!` once. Do not navigate away from unrelated work, enter credentials or retry an uncertain submission. If no Claude conversation is open or login is required, ask the user to prepare it.
- [ ] Capture the resulting conversation and verify the greeting appears as a user message. Report actual visible evidence separately from event dispatch; stop if capture, input or permissions cannot be verified.
- [ ] Test switching to another user-approved ordinary app and taking an observation to verify this is not a DuckDuckGo-specific implementation. Do not type into another app without a user-requested task.
- [ ] Record checks, changed paths, remaining limitations and rollback: disable/remove only the new profile rows and restore the profile backup if necessary; screenshots already in durable history follow existing attachment retention.

## Execution choice

Recommended: native same-session implementation with an independent final code review. These tasks share the same request types, coordinate mapping, native helper and running GUI deployment, so a single implementer minimizes integration drift. A subagent-driven implementation remains available if the user prefers per-task independent review.
