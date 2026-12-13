# Memory roadmap

**Development preview · 13 December 2026** · [Run Memory](README.md#run-the-app) · [Product principles](README.md#eight-product-principles)

Memory helps people capture, connect and retrieve personal knowledge. The next question is **“What have I changed my mind about this year?”** The answer should let someone compare their own words and decide what changed.

## What works today

All 16 feature PRs below are on `main` for iPhone, iPad and native Mac. The app is still a development preview. Use fictional data while testing.

| Stage | Available in the app | Current limits |
| --- | --- | --- |
| Storage | [Capture and link notes offline][1], [delete][3], [export][4], [restore][5] and [browse by day][6]. [Attach media][7], [share into the inbox][8] and [sync through a folder][9]. | One attachment up to 10 MB per memory. Sync is manual. Exports and sync files are unencrypted. |
| Understanding | [Search reflections][2], [search by meaning][10], [review suggested links][11] and [ask questions with citations][12]. [Limit recall by date][15]. | Suggestions compare the latest 100 originals. Ask Memory uses local retrieval and English follow-up rules. |
| Metacognition | [Compare recurring language][13] and [separate a recorded decision from later explanations][16]. | The app looks for repeated words and English contrast phrases. A note’s save date can differ from the date of the decision. |
| Imagination | [Generate a possibility from two originals][14] and preserve its origin through export, restore and sync. | Local prompts work offline. The optional Apple Intelligence path needs device verification. Generated ideas stay out of answers about the past. |

The [PR #16 verification run](https://github.com/mohamadrezakoohkan/memory-ios/actions/runs/49071676910) passed 45 Swift tests, both app builds and interaction tests on two simulators and a native Mac. [PR #16][16] includes reviewed screenshots for all three platforms.

## Proposed next milestone

### Revisit a change of mind in Ask Memory

[Thinking patterns][13] already finds possible shifts across the notebook. [Dated recall][15] can restrict a question to a period. Bring those capabilities together in **Ask Memory**. Start with possible changes during the year, then let the reader narrow the question to one topic, such as working alone.

Consider three fictional notes from the same year.

| Saved | Original |
| --- | --- |
| February 3 | “I prefer working alone.” |
| June 12 | “I no longer prefer working alone when I’m learning something new.” |
| October 8 | “For deep work I still prefer working alone.” |

A useful answer would show the February and June passages together and keep October visible as a counterexample. It would ask whether the preference changed or whether it depends on the task.

**Acceptance checks**

- Apply the requested calendar period before comparing notes. Keep follow-ups in that period.
- Let the reader open each dated original, inspect contradictory evidence and dismiss an unhelpful comparison.
- Count repeated copies once. Exclude imagined entries. If only one position is supported, say so.
- Test on iPhone, iPad and Mac with a duplicate note, a note outside the period and a case with no second position.

## Proposed follow-up work

| Order | Question | What the next improvement adds |
| --- | --- | --- |
| 1 | What problems keep coming back? | Find distinct episodes even when the wording changes. Show a counterexample and let the reader split an incorrect grouping. |
| 2 | Which older idea connects to this one? | Look beyond the latest 100 originals. Explain the proposed connection, cite both notes and preserve the choice to accept or dismiss it. |
| 3 | What happened when I tried that idea? | Link a saved possibility to a later observation. Keep inspiration, generated text and observed outcome separate when opening, exporting or restoring the notebook. |

## Checks before wider testing

These checks can run alongside feature work. Each one addresses a gap in the current evidence.

- **Capture and sharing.** On signed builds, record and play audio, select a photo, preview a document and share a link from another app. Verify that pending items stay outside the notebook until accepted.
- **Data recovery.** Sync two devices through a real file provider. Interrupt a transfer, make conflicting offline changes, delete a linked memory and restore a backup. Check that retries preserve originals and that the preview explains removals.
- **Privacy and scale.** Decide how to protect portable copies before recommending personal data. Measure launch time, memory use and search latency with a large fictional notebook containing attachments.
- **Platform behavior.** Resize an iPad window with a selection, check VoiceOver and larger text, and compare on-device models with the fallback behavior when model assets are unavailable.

See the [acceptance questions](README.md#questions-that-guide-acceptance) and [verification guide](README.md#verify-the-interface) for the ongoing product and engineering criteria.

[1]: https://github.com/mohamadrezakoohkan/memory-ios/pull/1
[2]: https://github.com/mohamadrezakoohkan/memory-ios/pull/2
[3]: https://github.com/mohamadrezakoohkan/memory-ios/pull/3
[4]: https://github.com/mohamadrezakoohkan/memory-ios/pull/4
[5]: https://github.com/mohamadrezakoohkan/memory-ios/pull/5
[6]: https://github.com/mohamadrezakoohkan/memory-ios/pull/6
[7]: https://github.com/mohamadrezakoohkan/memory-ios/pull/7
[8]: https://github.com/mohamadrezakoohkan/memory-ios/pull/8
[9]: https://github.com/mohamadrezakoohkan/memory-ios/pull/9
[10]: https://github.com/mohamadrezakoohkan/memory-ios/pull/10
[11]: https://github.com/mohamadrezakoohkan/memory-ios/pull/11
[12]: https://github.com/mohamadrezakoohkan/memory-ios/pull/12
[13]: https://github.com/mohamadrezakoohkan/memory-ios/pull/13
[14]: https://github.com/mohamadrezakoohkan/memory-ios/pull/14
[15]: https://github.com/mohamadrezakoohkan/memory-ios/pull/15
[16]: https://github.com/mohamadrezakoohkan/memory-ios/pull/16
