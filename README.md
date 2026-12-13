# Memory

A personal knowledge companion for iPhone, iPad and native macOS.

Memory helps people remember their past, understand their thinking and imagine their future. Someone should be able to save a thought in seconds and, years later, discover how it shaped a decision.

**Status** · Development preview for capture, retrieval, connections, reflection and imagination. Each installation has its own local database. Use sample data during development. You can export, restore and delete local memories. Optional folder sync is manual. Search by meaning runs locally.

See the [roadmap](ROADMAP.md) for merged features, the proposed next milestone and remaining device checks.

## Write and revisit a memory

Choose **New memory** to start writing. On Mac, Shift-Command-M opens the editor. If you cancel with text or an attachment, choose **Keep writing** to return to the draft or **Discard** to close it. Drafts belong to the current window.

The library groups memories by day. Search keeps matches in relevance order. In a split view, **Open memory** opens the most recent memory or the first search match when nothing is selected. **Explore** groups tools under Find, Reflect and Notebook.

## Attach a photo, recording or document

When composing a memory, choose **Photo**, **File** or **Record**. Stop recording before saving. Save a caption or leave it blank to use the filename. Open the attachment from the original with Quick Look. Search also matches filenames. One file up to 10 MB per memory is supported. Attachments are copied into the local SQLite database. The current app loads the full collection into memory, so keep collections small.

## Share from another app

Choose **Save to Memory** in the system share sheet for a web link or plain text up to 1 MB. Confirm the preview, then open **Explore → Inbox** in Memory to save or discard the item. The original sharing time is preserved. Pending items stay in a private local app group and are excluded from exports.

For signed builds, enable the same App Group (group.com.mohamadrezakoohkan.memory) on each host and its Share extension with the same development team. Enable the extension in system sharing settings if hidden.

## Sync your devices

In **Explore → Sync devices**, choose a dedicated, trusted folder available to all your devices, for example a private folder in iCloud Drive. Review changes, then apply and publish. Let the provider transfer the files before repeating on the next device. Return to the first device to pull any changes from the others. Nothing runs in the background.

Each installation publishes its own **unencrypted** full snapshot with attachments. Use small collections. Anyone with write access could add or remove memories. Deletions propagate for previously published items, including links. Deletion markers win over old copies and restores with the same IDs. Back up before syncing and choose a new empty folder for an independent restored collection. Old device files and provider history may retain deleted content. Conflicting originals or duplicate connections stop the preview. If publishing fails after the local transaction succeeds, retry with the same folder.

## Search by meaning

Open **Explore → Search by meaning**. Try “travel” to recover a note about a journey. Exact phrases rank first. Other matches show whether shared wording, related terms or the English sentence embedding model supplied by the OS led to the result. If the model is unavailable the app uses word overlap and a small English vocabulary. It never requests model downloads. Open a row to check the original and its reflections. The regular library search stays literal.

## Review possible connections

In **Explore → Suggested connections**, compare two originals side by side in time. Open either source, dismiss the pair on this installation, or save a bidirectional link. The app compares the latest 100 entries with the same local words, concepts and optional embedding model used for search. A suggestion can be wrong, especially where wording is similar and opinions differ. Only your explicit choice creates a connection. No generated text is saved as a reflection.

## Ask Memory

Ask a question under **Explore → Ask Memory**. Answers use passages from the notebook. Open a numbered source to read the original. Ask **Earliest** or **Latest** for a save date, **Why?** for passages that explicitly mention a reason, or **More** for the next matches. Date answers refer to capture or reflection time. Answers use local retrieval and simple English follow-up rules. Closing the view or changing the notebook clears the conversation.

Add a time period to narrow the answer. Try “What was that business idea I had three months ago?” or “Travel in December 2023”. The calendar label shows the dates searched. “Three months ago” means that entire calendar month in your local time zone. The app checks each original’s capture time and each reflection’s own save time. An empty period stays empty.

Use **today**, **yesterday**, **this** or **last** week, month or year, a number of days, weeks, months or years **ago**, or an English month name with a four-digit year. **Earliest**, **Latest**, **Why?** and **More** stay within the same dates. Ask “What about last month?” to keep the topic and change the dates. A new question without a date searches all time.

### Revisit a decision

Ask “Why did I decide to move?” or ask about moving and choose **Why?**. Memory looks for an explicit first-person choice such as “I decided to move because I could walk to work.” The answer quotes the decision note and separates it from later linked reflections. It can also show a later note about the same subject that starts with “Looking back”, “In hindsight” or “In retrospect”. Open a citation to read its source.

Dates show when each passage was saved. A later interpretation cannot fill in a missing reason in the original. If several decisions match, narrow the question by date or add detail. A date filter applies to both the note and later evidence. The rules recognize a limited set of English phrases and can miss indirect wording. Generated ideas are excluded.

## Compare your thinking over time

**Explore → Thinking patterns** compares repeated words across distinct notes saved on different days. Exact repeats after case and whitespace normalization count once. A later phrase such as “no longer” can surface a possible counterexample. Open the dated originals to check the context or dismiss a comparison for this session. These prompts make no claim about your personality or what caused a change.

## Imagine something new

Choose **Explore → Imagine** with at least two originals. Change either source and try another idea. Local prompts combine words from the two notes without needing a model. Builds with the Foundation Models framework on eligible iOS, iPadOS and macOS 26 or later devices can also ask Apple Intelligence to propose a short experiment on device.

Nothing is saved until you choose **Save idea**. An imagined entry keeps its method and two source references. Deleting a source leaves the idea intact, including any words it borrowed. Delete the idea separately to remove those words. Literal search can find imagined entries. Meaning search, Ask Memory, thinking patterns, connection suggestions and new prompts exclude imagined entries as evidence. Update all devices before syncing version 3 archives.

## Run the app

Use a Mac with Xcode 16.3 or later, a matching simulator runtime and [mise](https://mise.jdx.dev/). Review the task definitions in [mise.toml](mise.toml) before trusting the checkout.

```sh
mise trust
mise run generate
open Memory.xcworkspace
```

Choose the **Memory** scheme for iPhone or iPad (iOS 17 and later), or **MemoryMac** for a native Mac window (macOS 14 and later). Press ⌘R. Xcode resolves the pinned GRDB dependency on the first build. The app works offline after installation.

| Command | Scope |
| --- | --- |
| `mise run test` | Run Swift Testing against temporary SQLite databases. Requires Swift 6.1 or later and SQLite development headers. Linux uses LLD. |
| `mise run generate` | Generate the workspace using Tuist 4.65.0. |
| `mise run build` | Generate and compile both debug apps without signing on macOS. |
| `mise run verify` | Run shared tests and both builds on macOS. |
| `mise run ui iPhone` | Run the offline journey on an iPhone simulator. |
| `mise run ui iPad` | Run it on an iPad simulator, including rotation with a selection. |
| `mise run ui Mac` | Run it in the native Mac app, including keyboard capture and separate windows. |

The [shared Swift package](Packages/MemoryKit) separates feature state and validation from the GRDB adapter. The [SwiftUI app](App) shares the journal across windows and keeps navigation and search local to each window. The app searches original text and connection reflections offline in memory. A connection owns its dated reflection. Removing the connection removes that reflection after confirmation and preserves both originals.

## Find a memory through a reflection

Connect “A reading group by the footbridge” to “The library courtyard” and write “Both places have benches” as the reflection. Reopen the app and search for “benches”. Both originals appear with a **Reflection** excerpt. Open either one to read the full reflection, see its date and follow the link to the other original. Removing the connection removes those matches.

Original text matches come first. Each memory appears once. If several reflections match, the newest matching one supplies the excerpt. Clearing search restores the full list in capture order.

## Browse by capture date

Choose **Timeline** in the library to see days with saved originals, grouped by month. Each day shows a preview of the newest original and the number of memories saved that day. Choose a day to filter the library, then search within it. **All dates** clears the date filter and keeps your search.

The timeline uses the local calendar and the original capture time. A reflection written later never moves the original. Each window has its own date filter. Following a link to a different day clears the filter so the other original is visible.

## Export your notebook

Choose **Notebook files** (the ellipsis) → **Export memories** on iPhone or iPad, or the up arrow at the bottom of the Mac sidebar. Review the counts, choose a location and save. The snapshot includes every saved memory on this installation, even when search is active. Unsaved drafts are excluded.

The JSON file is **unencrypted**. Choose a private local folder for an offline copy. A cloud folder may synchronize it. Deleting a memory later leaves existing copies untouched.

The JSON file contains three fields.

- `formatVersion` set to 1 for text, 2 for media or 3 when generated ideas are included. Version 3 preserves the method and both source IDs. Version 2 embeds each attachment name and Base64 bytes. Exported media can contain private metadata.
- `entries` containing each original's `id`, verbatim `text` and `capturedAt`.
- `connections` containing `id`, the two entry IDs (`first` and `second`), verbatim `reflection` and `createdAt`. Each connection appears once.

IDs are UUID strings. Times are Unix seconds with fractional precision.

## Restore a notebook

Choose **Notebook files** (the ellipsis) → **Import memories** on iPhone or iPad, or the down arrow at the bottom of the Mac sidebar. Select a version 1, 2 or 3 Memory JSON export. Review how many memories and connections will be added and how many records are already saved. Choose **Cancel** to leave the notebook alone or **Import** to add the missing records. The file stays unchanged.

- An import can restore deleted memories, connections and reflections. Existing memories are never replaced. Matching IDs and contents are skipped. Two originals with the same text and different IDs remain distinct.
- Incomplete files, repeated IDs within the file, conflicting records and duplicate connection pairs stop the entire import. If the notebook changes after preview, reopen the file to review fresh counts.
- The app reads the archive into memory. Choose a trusted file. Exported JSON contains readable personal data.

The UI test supplies a fictional JSON file at the file picker boundary in an isolated Debug notebook. It cancels the preview, imports, relaunches, retries the same file and follows the restored link. To test the system picker manually, choose a local JSON export from Files or Finder and verify the counts before confirming.

## Delete a memory

Open the memory and choose the trash button beside **Original**. Cancel to leave everything intact. Confirm **Delete** to permanently remove that memory, all links touching it and their reflections from this installation. Other originals and links between them stay intact. There is no undo.

To keep both originals and remove only a connection, use the minus button on the connection instead.

## Verify the interface

On macOS, install the matching iOS Simulator runtime for the mobile runs and allow Xcode to run UI tests. Each test launches a Debug build with a unique database in temporary storage. The test reuses that database when it relaunches the app. It enters fictional notes through the interface and checks the original text, dates, search results, reflection, navigation and both outcomes of removing a link.

Open the result bundle under `.artifacts/<destination>.<run>/Test.xcresult` in Xcode. The adjacent `attachments` directory contains the screenshots and accessibility trees. In GitHub Actions, download the corresponding `UI-iPhone`, `UI-iPad` or `UI-Mac` artifact within seven days. Inspect the screenshots for clipping, overlapping controls and misplaced selections. Passing assertions alone cannot establish visual quality.

## What counts as a memory?

**A memory is the smallest thing a person wants to keep and return to.** A sentence, a photo, a voice note or a connection between two earlier ideas can stand on its own. People can save something before they know why it matters.

Imagine someone records this after a walk.

> The footbridge reopened on Friday. Today I walked across it and noticed every bench was full. I felt hopeful. Maybe we could hold the reading group here. This reminds me of the library courtyard.

One entry can contain all six kinds of information.

| Facet | What the person captured |
| --- | --- |
| Observation | Every bench was full. |
| Experience | I walked across the bridge. |
| Thought | Maybe we could hold the reading group here. |
| Emotion | I felt hopeful. |
| Factual claim | The footbridge reopened on Friday. |
| Relationship | This place reminds me of the library courtyard. |

These facets can overlap. None is required. “I felt hopeful” is a complete memory on its own. The reopening date is a claim recorded by the author. Independent verification would require another source.

A relationship can also be the whole insight. Someone might connect two old notes and write, “Both times, what helped was having a place to sit together.” Keep that new reflection with its own date and links to both originals.

## Three product pillars

| Pillar | What a person can do |
| --- | --- |
| **Capture** | Save text, voice, photos, screenshots, links or documents without choosing a category first. |
| **Connect** | Link memories directly and explore suggested relationships through people, places, time, concepts and similarities in meaning. |
| **Retrieve** | Find an original through search, conversation, a timeline or a relevant reminder, even when the exact wording is forgotten. |

## How knowledge keeps its origin

Distinguish what someone saved, what the system inferred and what it imagined. A single answer can contain all three. Show the distinction beside each part.

| Origin | Example | Required behavior |
| --- | --- | --- |
| **Recorded** | “I felt hopeful.” | Open the exact source passage or media item. Preserve the author's wording and distinguish capture time from event time when known. |
| **AI inference** | “You may prefer informal gathering places.” | Identify the supporting memories, explain the connection and let the person correct or dismiss it. |
| **AI imagination** | “What if the group tried a walking book club?” | Label it as a new possibility and link to any memories that inspired it. |

An idea someone records is still their idea, even when it describes an imaginary future. Saving an AI suggestion should preserve its origin. If the person later adds a reflection, keep it distinct from the original suggestion. Never silently rewrite an earlier memory to fit a later interpretation.

## Four stages of intelligence

| Stage | Human question | What success looks like |
| --- | --- | --- |
| **1. Storage** | What do I know? | I can recover the original, its context and when I saved it. |
| **2. Understanding** | How is everything connected? | I can follow a proposed connection back to the memories behind it. |
| **3. Metacognition** | Why do I think the way I do? | I can compare my reasoning over time, including evidence that challenges a pattern. |
| **4. Imagination** | What else could be possible? | I can turn earlier experiences into new possibilities while keeping their origins clear. |

## Eight product principles

1. **Private by default.** Give people control over what leaves their device and who can access it.
2. **Local-first and offline-capable.** Preserve the ability to capture and retrieve local memories without a connection.
3. **Frictionless capture.** Accept an incomplete thought immediately. Context can come later.
4. **Automatic organization.** Suggest structure and links without requiring manual filing. Let people change or remove them.
5. **Source-grounded AI.** Cite the original material behind claims about the user's past. Say when the record is insufficient.
6. **User-owned, exportable data.** Let people export originals, attachments, links and origin information in usable formats and delete what they choose.
7. **Cross-device continuity.** Preserve identity, edits and connections across devices. Surface conflicting edits for resolution.
8. **Epistemic integrity.** Keep recorded material, inference and imagination distinguishable through retrieval, editing, synchronization and export.

## Questions that guide acceptance

Use these questions to evaluate the product as it grows. Test with fictional records that include gaps and contradictions.

| Question | A useful answer must… |
| --- | --- |
| What was that business idea I had three months ago? | Find the dated original from a paraphrase and distinguish similar candidates. |
| Why did I decide to move? | Surface reasons written at the time, separate later reflections and acknowledge missing evidence. |
| What have I changed my mind about this year? | Show earlier and later positions side by side with their dates and sources. |
| Which of my ideas are connected without me realizing it? | Explain a possible link, cite both ideas and let me reject the suggestion. |
| What problems do I repeatedly encounter? | Show distinct examples, avoid counting duplicate captures and surface relevant counterexamples. |

## One collection across three platforms

- **iPhone** makes it quick to capture something in the moment and recall it on the go.
- **iPad** gives people room to arrange related memories, compare sources and explore connections.
- **Native Mac** supports research, synthesis and writing with multiple windows and keyboard commands.

Share business rules, persistence, synchronization and tests. Adapt navigation, input and window behavior to each platform. Follow the Apple Platform Engineering Foundation's seven principles of locality, determinism, observability, replaceability, verifiability, operability and platform independence.

## First milestone

Prove that a person can save something now and recover it later with its meaning intact. Start with local text and manual links.

1. Save the bridge entry offline without selecting a category. Reopen the app and confirm that the original text and capture time survive.
2. Save a separate courtyard note. Link the two, add a dated reflection and navigate back to either source.
3. Search for “reading group” offline. Open the exact entry and distinguish the later reflection from the original.
4. Remove the link and verify that both originals remain intact.

The first milestone is complete. Keep running this scenario on iPhone, iPad and native Mac to catch regressions. The [roadmap](ROADMAP.md#what-works-today) tracks the features added since then.
