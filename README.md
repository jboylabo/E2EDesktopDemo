# E2EDesktopDemo

A fully local SwiftUI macOS demo app — **Webhook & Event Inspector** — with an
end-to-end test suite driven by [`e2e`](https://www.npmjs.com/package/e2e) and
the [`@e2e-dev/desktop`](https://www.npmjs.com/package/@e2e-dev/desktop) engine.

The app simulates webhook/event traffic entirely in memory: no servers, no
network. The desktop engine reads and drives the app through the macOS
accessibility tree, so tests run in the background without taking your pointer,
focus, or keyboard.

## What's inside

```
E2EDesktopDemo/                  SwiftUI app sources
  InspectorModels.swift          Models + @Observable InspectorStore (local state)
  ContentView.swift              NavigationSplitView UI + accessibility identifiers
  SettingsView.swift             Settings window content (error rate, toggles)
  E2EDesktopDemoApp.swift        WindowGroup + Window(id: "settings") scenes
E2EDesktopDemo.xcodeproj/        Xcode project (Xcode 27 format)
tests/inspector.e2e.ts           E2E suite (7 tests)
e2e.config.ts                    Runner config: mac target, desktop() engine
E2E_DESKTOP_GUIDE.md             Full walkthrough article (Japanese)
```

## Requirements

- macOS 13 or later
- Xcode (tested with Xcode 27.2)
- Node.js `^22.22.3` or `>=24.8.0` (current v24.x / v26.x recommended)
- macOS privacy permissions granted to the app that starts the tests
  (your terminal, IDE, or CI agent):
  - **Accessibility** — required to read and drive the app
  - **Screen Recording** — required for screenshots and traces

> [!NOTE]
> `@e2e-dev/desktop` is **experimental**. Its version is pinned exactly in
> `package.json` on purpose; read the release notes before upgrading.

## Setup

```bash
npm install          # installs e2e + @e2e-dev/desktop (+ the macOS driver)
npm run build:app    # builds E2EDesktopDemo.app into build/Build/Products/Debug
npx e2e doctor       # checks driver, permissions, and the app bundle
```

`e2e.config.ts` points the `mac` target at
`build/Build/Products/Debug/E2EDesktopDemo.app`, so rebuild the app before a
test run whenever the Swift sources change.

## Run the tests

```bash
npm run test:e2e                 # headless-style: app stays in the background
npm run test:e2e:headed          # brings the app to the foreground

npx e2e run tests/inspector.e2e.ts:8    # run a single test by line
```

Every test calls `app.open()` in `beforeEach`, launches a fresh app instance,
and the runner quits it when the test ends.

## How the tests find elements

| Test API | SwiftUI source |
| --- | --- |
| `getByTestId('event-count-summary')` | `.accessibilityIdentifier(...)` |
| `getByRole('button', 'Simulate Event')` | button title / `.accessibilityLabel(...)` |
| `getByRole('textbox', 'Search events')` | text field name (its label/placeholder) |
| `getByText(...)` | static text |

`getByPlaceholder` is not supported on macOS — an unlabelled field is named by
its placeholder, so query it with `getByRole('textbox', name)` or
`getByLabel(name)`.

## Covered scenarios

- Event generation: `Simulate Event` appends a deterministic dummy event and
  selects it in the detail pane
- Retry: `Retry Delivery` flips a failed event to `200 OK` and bumps attempts
- Filtering: sidebar channel selection, status filter (`All` / `200 OK` /
  `422 / 500 Error`), and the search field (matches name and JSON payload)
- Multi-window: `desktop.waitForWindow()` opens the Settings window, changes
  the simulated error rate, then `desktop.window({ title })` + `activate()` +
  `close()` return to the main window and verify the new behavior

## Notes and limitations

- The menu bar is not readable; trigger settings via the in-app `Settings…`
  button (or a `ControlOrMeta` shortcut).
- Rows scrolled out of view read as hidden: role queries skip them, while
  `getByText` / `getByTestId` can still match them.
- `app.clearState()`, `app.back()`, `scrollTo`, `test.setup` sessions, and
  `video: 'on'` are not supported yet on the desktop target.
- All app state lives in memory (no `UserDefaults`), so every `app.open()`
  starts from a clean, deterministic state.
- Generated output is ignored by git: `build/`, `.e2e/`, `node_modules/`, and
  Xcode user state (`xcuserdata/`).

See [E2E_DESKTOP_GUIDE.md](./E2E_DESKTOP_GUIDE.md) for a step-by-step
walkthrough (Japanese), and `node_modules/e2e/docs/desktop.mdx` for the
offline copy of the desktop engine documentation.
