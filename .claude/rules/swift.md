---
paths:
  - "**/*.swift"
---

# Swift

`AGENTS.md` § General development principles and § Testing philosophy apply; this adds what is
specific to Swift here. For SwiftUI and the APIs new in this OS release, follow Apple's
`swiftui-specialist`, `swiftui-whats-new-27` and `modernize-tests` skills rather than memory,
which predates them.

- **Swift 6 language mode with strict concurrency.** Fix a concurrency diagnostic at its cause:
  make the type `Sendable`, move the state into an actor, or isolate it. Don't reach for
  `@unchecked Sendable`, `nonisolated(unsafe)` or `@preconcurrency` to silence it.
- **`@MainActor` only where a view needs it**: the `@Observable` models views read, and the views.
  Logic in the package stays nonisolated so it runs, and is tested, off the main thread.
- **`@Observable`, never a new `ObservableObject`**, and no Combine for new state.
- **Swift Testing, not XCTest**, for unit tests: `@Test`, `@Suite`, `#expect`, `#require`.
  XCTest is only for UI tests, which Swift Testing can't drive.
- **Where things live:** logic and its tests in `Packages/PhotoCleanupKit`, under `Sources/` and
  `Tests/` with matching paths. `AGENTS.md` § Where code goes says what may go in the app target.
- **Formatting is `swift format`**, configured in [`.swift-format`](../../.swift-format). A hook
  formats each file Claude edits, `just fmt` formats the rest, and `just lint` checks. Don't
  hand-format against it.
