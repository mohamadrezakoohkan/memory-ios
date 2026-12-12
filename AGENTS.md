# Working on Memory

Read the [first milestone](README.md#first-milestone) before changing behavior. Keep the product vision separate from shipped capabilities.

## Boundaries

- Keep validation, bidirectional links, state transitions and search in MemoryCore. It has no UI or GRDB dependency.
- Keep migrations and database work in MemorySQLite. Use a single transaction for a write and its resulting snapshot. Use a fresh temporary database in each test.
- Keep user text verbatim. Keep capture time and reflection time separate. Never infer a category, overwrite an original or log personal text.
- Share the journal across windows. Keep drafts, search and selection scoped to each window. Prefer native SwiftUI controls for each destination.

## Verify the change

1. Reproduce the affected behavior from a small fixture. Use fictional content only.
2. Run `mise run test`. For Apple changes, run `mise run verify` on macOS and open the generated workspace.
3. Run `mise run ui iPhone`, `mise run ui iPad` and `mise run ui Mac` on macOS for shared UI changes. Inspect the screenshots and accessibility trees under `.artifacts/`. Exercise the [saved bridge and courtyard scenario](README.md#first-milestone) on iPhone, iPad and native Mac separately. Close and reopen the app to check persistence. Follow the connection in both directions. Cancel removal once before confirming it.
4. Check compact navigation on iPhone. On iPad, resize the window with an entry selected. On Mac, use Shift-Command-M to capture and compare selections in two windows.
5. For failures, repeat the smallest failing check after correction. Report exact commands, results, destinations, sample screenshots for visible changes and outstanding checks. A build alone provides no UI evidence.

Use `mise tasks` to discover available commands. Never distribute a build during routine verification.

## Pull requests

Use the [pull request template](.github/pull_request_template.md) for the description, including when opening a PR from the CLI. For visible changes, embed a reviewed screenshot from the current UI run for each affected platform. Use fictional data only. Link the full CI run separately and identify the tested commit. Refresh the images when the UI changes.

### Automatic progression

When working on Reza’s feature queue, merge each ready PR without waiting for another approval and continue to the next in-scope task. Verify the current head, passing CI, applicable interaction and visual checks, and completed PR description first. Respect branch protections and any explicit pause or scope limit from Reza. Stop at the agreed checkpoint or a blocker that needs his decision.
