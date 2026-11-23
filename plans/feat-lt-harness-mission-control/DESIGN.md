# lt harness integration (Mission Control)

Three small, isolated changes so an external harness (`lt proxy`: one master agent supervising child agent
sessions) can show and control its work natively. Each is its own commit and could go upstream on its own.

## A. Per-surface status strip (~150-200 lines)

A thin bar above a terminal: TLDR text, lifecycle stage, completion bar. Set from the CLI.

- State: `@Published var statusStrip` on `TerminalPanel` (precedent: `agentWakeFailure`, `Sources/Panels/TerminalPanel.swift:110`).
- View: `Sources/Panels/SurfaceStatusStrip.swift`, mounted in the `TerminalPanelView` VStack next to
  `AgentWakeFailureBanner` (`Sources/Panels/TerminalPanelView.swift:93-104`). Dock panes get it for free.
- Socket: v2 `surface.status.set` / `surface.status.clear` (copy `surface.trigger_flash`); add to
  `TerminalController+Capabilities.swift`.
- CLI: `cmux surface status set --surface X --tldr … --stage … --progress 0.6` / `clear`
  (`runSurfaceCommand`, `CLI/cmux.swift:11575`); row in `docs/cli-contract.md`.
- Not persisted: the harness re-pushes after a restart.
- Caller text uses `Text(verbatim:)`; any label needs the nine locales.

## B. Human-only decisions on Feed (~30-50 lines + test)

Feed already blocks a caller until a human answers (`feed.push`, card in the right sidebar, banner buttons).
Gap: `feed.*.reply` socket verbs let any socket client answer, including the agent that asked.

- `feed.push` accepts `"_human_only": true`; `FeedCoordinator` records those request ids.
- `socketWorkerV2Response` rejects `feed.*.reply` for a human-only id (`Sources/TerminalController.swift:1862-1867`).
  UI paths (`FeedPanelView`, notification actions, the paired phone) call `deliverReply` directly and keep working.
- Optional hardening: Touch ID (`LAContext`) before a human-only approve, since Accessibility automation can click.
- Wait cap is 120 s: the harness re-pushes in a loop.

## C. Host data for custom sidebars (~60 lines)

- `HostSidebarData.shared.values`, merged in the one funnel
  (`Sources/ContentView+RightSidebarCommandPalette.swift:305-333`); built-in keys win; payload capped.
- v2 `sidebar.data.set {key, json}` / `sidebar.data.clear`; CLI `cmux sidebar data set <key> <json>`.
- Doc: "Live data" section of `docs/custom-sidebars.md`.

## Build and verify

`./scripts/setup.sh`, then `CMUX_DEV_BACKEND_MODE=local ./scripts/reload.sh --tag lt --launch`. The tagged build
(`cmux DEV lt`) runs beside the installed cmux with its own socket. Package tests first
(`swift test --package-path Packages/macOS/<Pkg>`), then `scripts/verify-local.py`.
