import XCTest
#if os(iOS)
import UIKit
#endif

final class MemoryFlowTests: XCTestCase {
    @MainActor
    func testOfflineMemories() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        let bridge = "A reading group by the footbridge"
        let courtyard = "The library courtyard"
        let reflection = "Both places have benches"
        app.launchEnvironment["MEMORY_TEST_RUN"] = UUID().uuidString
        app.launchEnvironment["MEMORY_TEST_FILE"] = "picnic.txt"
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]

        func item(_ identifier: String) -> XCUIElement {
            app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        }

        func require(_ element: XCUIElement, _ description: String, timeout: TimeInterval = 10) {
            if !element.waitForExistence(timeout: timeout) {
                print(app.debugDescription)
                XCTFail("Missing \(description)")
            }
        }

        func press(_ element: XCUIElement) {
            require(element, "control \(element)")
            #if os(macOS)
            element.click()
            #else
            element.tap()
            #endif
        }

        func content(_ element: XCUIElement) -> String {
            [element.label, element.value as? String ?? ""].joined(separator: " ")
        }

        func checkText(_ id: String, _ expected: String) {
            let field = item(id)
            require(field, id)
            // Query the same first match before waiting and again after a slow snapshot.
            func matches() -> Bool {
                field.label.contains(expected) || (field.value as? String ?? "").contains(expected)
            }
            if matches() { return }
            let predicate = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", expected, expected)
            let expectation = XCTNSPredicateExpectation(predicate: predicate, object: field)
            if XCTWaiter.wait(for: [expectation], timeout: 20) != .completed && !matches() {
                print(app.debugDescription)
                XCTFail("Expected \(expected) in \(id), got \(content(field))")
            }
        }

        func record(_ name: String) {
            #if os(macOS)
            let image = app.windows.firstMatch.screenshot()
            #else
            // Element screenshots can crop the rotated simulator to portrait bounds.
            let image = XCUIScreen.main.screenshot()
            #endif
            let screenshot = XCTAttachment(screenshot: image)
            screenshot.name = name
            screenshot.lifetime = .keepAlways
            add(screenshot)
            let tree = XCTAttachment(string: app.debugDescription)
            tree.name = "\(name)-hierarchy"
            tree.lifetime = .keepAlways
            add(tree)
        }

        func launch() {
            app.launch()
            require(item("new-memory"), "library")
        }

        func chooseFileAction(_ name: String, identifier: String) {
            #if os(iOS)
            press(item("notebook-files"))
            press(app.buttons[name].firstMatch)
            #else
            press(item(identifier))
            #endif
        }

        func importMemories() {
            chooseFileAction("Import memories", identifier: "import-memories")
        }

        func capture(_ text: String) {
            #if os(macOS)
            app.typeKey("m", modifierFlags: [.shift, .command])
            #else
            press(item("new-memory"))
            #endif
            let editor = item("memory-text")
            press(editor)
            editor.typeText(text)
            if text == bridge {
                record("26-compose")
                press(item("cancel-memory"))
                let keep = app.buttons["Keep writing"].firstMatch
                require(keep, "draft protection")
                record("28-draft")
                press(keep)
                checkText("memory-text", text)
            }
            if text == "Old picnic plan" {
                press(item("attach-file"))
                require(item("remove-attachment"), "selected file")
            }
            press(item("save-memory"))
            checkText("original-text", text)
        }

        #if os(iOS)
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        #endif
        app.launchEnvironment["MEMORY_TEST_SHARE"] = "yes"
        launch()
        press(item("explore-library"))
        press(item("show-inbox"))
        checkText("inbox-text", "https://example.org/orchard")
        record("16-inbox")
        press(item("accept-share"))
        XCTAssertTrue(item("accept-share").waitForNonExistence(timeout: 10))
        app.terminate()
        app.launchEnvironment.removeValue(forKey: "MEMORY_TEST_SHARE")
        launch()
        checkText("memory-row", "https://example.org/orchard")
        press(item("explore-library"))
        press(item("show-sync"))
        press(item("choose-sync"))
        checkText("sync-count", "Memories 1")
        record("17-sync")
        press(item("apply-sync"))
        checkText("sync-result", "Published to Personal")
        app.terminate()
        app.launchEnvironment["MEMORY_TEST_RUN"] = UUID().uuidString
        // An independent notebook for the Explore tools.
        app.launchEnvironment["MEMORY_IMPORT_JSON"] = """
        {"formatVersion":1,"entries":[
          {"id":"00000000-0000-0000-0000-000000000011","text":"I prefer a quiet train journey to the coast.","capturedAt":1700000000},
          {"id":"00000000-0000-0000-0000-000000000012","text":"The rail trip gave me time to sketch.","capturedAt":1703800000},
          {"id":"00000000-0000-0000-0000-000000000013","text":"I no longer prefer a quiet train. I like talking to people.","capturedAt":1710000000}
        ],"connections":[]}
        """
        launch()
        importMemories()
        press(item("confirm-import"))
        require(item("memory-row"), "Explore examples")
        record("25-library")
        press(item("explore-library"))
        require(item("show-meaning"), "explore search")
        record("27-explore")
        press(item("show-meaning"))
        press(item("meaning-field"))
        item("meaning-field").typeText("travel")
        press(item("meaning-search"))
        require(item("meaning-match"), "a journey or trip")
        record("18-meaning")
        press(item("meaning-match"))
        require(item("original-text"), "original behind a match")
        app.terminate()
        launch()
        press(item("explore-library"))
        press(item("show-suggestions"))
        require(item("accept-pair"), "suggested connection")
        record("19-pair")
        press(item("dismiss-pair"))
        press(item("reset-pairs"))
        press(item("accept-pair"))
        require(item("suggestion-saved"), "accepted connection")
        app.terminate()
        launch()
        press(item("explore-library"))
        press(item("show-ask"))
        press(item("ask-field"))
        item("ask-field").typeText("What about travel?")
        press(item("ask-submit"))
        require(item("ask-citation"), "grounded answer")
        press(item("ask-earliest"))
        checkText("ask-answer", "earliest match")
        record("20-ask")
        press(item("ask-citation"))
        checkText("original-text", "I prefer a quiet train journey")
        app.terminate()
        launch()
        press(item("explore-library"))
        press(item("show-ask"))
        press(item("ask-field"))
        item("ask-field").typeText("Travel in December 2023")
        press(item("ask-submit"))
        checkText("ask-period", "2023")
        checkText("ask-answer", "rail trip")
        record("23-dated-recall")
        press(item("ask-earliest"))
        checkText("ask-answer", "December")
        press(item("ask-citation"))
        checkText("original-text", "The rail trip gave me time to sketch.")
        app.terminate()
        launch()
        press(item("explore-library"))
        press(item("show-patterns"))
        checkText("pattern-heading", "Possible shift")
        require(item("open-source"), "dated evidence")
        record("21-pattern")
        press(item("open-source"))
        checkText("original-text", "I prefer a quiet train journey")
        app.terminate()
        launch()
        press(item("explore-library"))
        press(item("show-imagine"))
        checkText("possibility", "zine")
        press(item("another-idea"))
        checkText("possibility", "walk")
        record("22-imagine")
        press(item("save-idea"))
        checkText("entry-origin", "Imagined possibility")
        app.terminate()
        launch()
        press(item("memory-row"))
        checkText("entry-origin", "Imagined possibility")
        press(item("open-source"))
        checkText("original-text", "I no longer prefer")
        app.terminate()
        app.launchEnvironment["MEMORY_TEST_RUN"] = UUID().uuidString
        // The reflection deliberately uses different words from the decision.
        app.launchEnvironment["MEMORY_IMPORT_JSON"] = """
        {"formatVersion":1,"entries":[
          {"id":"00000000-0000-0000-0000-000000000022","text":"I decided to move because I could walk to work.","capturedAt":1700000000},
          {"id":"00000000-0000-0000-0000-000000000021","text":"First week in the new flat.","capturedAt":1703800000}
        ],"connections":[
          {"id":"00000000-0000-0000-0000-000000000023","first":"00000000-0000-0000-0000-000000000021",
           "second":"00000000-0000-0000-0000-000000000022","reflection":"Looking back, I wanted to be near friends.","createdAt":1710000000}
        ]}
        """
        launch()
        importMemories()
        press(item("confirm-import"))
        require(item("memory-row"), "decision examples")
        press(item("explore-library"))
        press(item("show-ask"))
        press(item("ask-field"))
        item("ask-field").typeText("Why did I decide to move?")
        press(item("ask-submit"))
        checkText("ask-answer", "gives a reason")
        require(item("decision-note"), "decision note")
        require(item("decision-later"), "later reflection")
        record("24-decision")
        press(item("decision-later"))
        checkText("original-text", "I decided to move because I could walk to work.")
        checkText("reflection-text", "Looking back, I wanted to be near friends.")
        app.terminate()
        app.launchEnvironment["MEMORY_TEST_RUN"] = UUID().uuidString
        // A separate temporary notebook exercises import without depending on Files recents.
        app.launchEnvironment["MEMORY_IMPORT_JSON"] = """
        {"formatVersion":1,"entries":[
          {"id":"00000000-0000-0000-0000-000000000001","text":"Garden journal","capturedAt":1700000000},
          {"id":"00000000-0000-0000-0000-000000000002","text":"Orchard visit","capturedAt":1703800000}
        ],"connections":[
          {"id":"00000000-0000-0000-0000-000000000003","first":"00000000-0000-0000-0000-000000000001",
           "second":"00000000-0000-0000-0000-000000000002","reflection":"Apple blossoms","createdAt":1703800120}
        ]}
        """
        launch()
        let cancelImport = app.buttons.matching(identifier: "cancel-import").firstMatch
        importMemories()
        checkText("import-entries", "2")
        checkText("import-links", "1")
        checkText("import-skipped", "0")
        record("11-import")
        press(cancelImport)
        XCTAssertTrue(cancelImport.waitForNonExistence(timeout: 10))
        XCTAssertFalse(item("memory-row").exists)
        importMemories()
        press(item("confirm-import"))
        checkText("memory-row", "Orchard visit")
        app.terminate()
        launch()
        importMemories()
        require(item("nothing-new"), "duplicate import explanation")
        checkText("import-skipped", "3")
        XCTAssertFalse(item("confirm-import").exists)
        record("12-duplicate")
        press(cancelImport)
        XCTAssertTrue(cancelImport.waitForNonExistence(timeout: 10))
        let days = app.buttons.matching(identifier: "timeline-day")
        let visibleRows = app.buttons.matching(identifier: "memory-row")
        press(item("timeline-button"))
        require(days.element(boundBy: 1), "two distinct capture days")
        XCTAssertEqual(days.count, 2)
        record("13-timeline")
        press(days.element(boundBy: 1))
        checkText("memory-row", "Garden journal")
        XCTAssertEqual(visibleRows.count, 1)
        record("14-day")
        press(item("clear-day"))
        checkText("memory-row", "Orchard visit")
        XCTAssertEqual(visibleRows.count, 2)
        press(item("timeline-button"))
        press(days.firstMatch)
        require(item("clear-day"), "active date filter")
        XCTAssertEqual(visibleRows.count, 1)
        press(item("memory-row"))
        checkText("original-text", "Orchard visit")
        checkText("reflection-text", "Apple blossoms")
        press(item("follow-link"))
        checkText("original-text", "Garden journal")
        app.terminate()
        app.launchEnvironment.removeValue(forKey: "MEMORY_IMPORT_JSON")
        app.launchEnvironment["MEMORY_TEST_RUN"] = UUID().uuidString
        launch()
        record("01-empty")
        capture(bridge)
        require(item("captured-at"), "original capture date")
        let captured = content(item("captured-at"))
        XCTAssertFalse(captured.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        app.terminate()
        app.launchEnvironment["MEMORY_TEST_DARK"] = "yes"
        launch()
        app.launchEnvironment.removeValue(forKey: "MEMORY_TEST_DARK")
        require(item("memory-row"), "persisted bridge")
        let temporary = "Old picnic plan"
        capture(temporary)
        require(item("preview-file"), "persisted file")
        record("15-media")
        press(item("link-memory"))
        press(item("link-candidate"))
        press(item("reflection"))
        item("reflection").typeText("Bring lunch")
        press(item("save-link"))
        checkText("reflection-text", "Bring lunch")
        #if os(macOS)
        let deleteDialog = app.sheets.firstMatch
        #else
        let deleteDialog = app.alerts.firstMatch
        #endif
        press(item("delete-memory"))
        require(deleteDialog.buttons["Cancel"], "delete warning")
        record("08-delete")
        press(deleteDialog.buttons["Cancel"])
        checkText("original-text", temporary)
        checkText("reflection-text", "Bring lunch")
        press(item("delete-memory"))
        press(deleteDialog.buttons["Delete"])
        XCTAssertTrue(item("original-text").waitForNonExistence(timeout: 10))
        checkText("memory-row", bridge)
        app.terminate()
        launch()
        checkText("memory-row", bridge)
        XCTAssertEqual(app.buttons.matching(identifier: "memory-row").count, 1)
        record("09-survivor")
        capture(courtyard)
        press(item("link-memory"))
        press(item("link-candidate"))
        let field = item("reflection")
        press(field)
        field.typeText(reflection)
        press(item("save-link"))
        checkText("reflection-text", reflection)
        require(item("linked-at"), "reflection date")
        record("02-connected")
        press(item("follow-link"))
        checkText("original-text", bridge)
        XCTAssertEqual(content(item("captured-at")), captured)
        press(item("follow-link"))
        checkText("original-text", courtyard)
        #if os(iOS)
        if isPad {
            let width = app.frame.width
            XCUIDevice.shared.orientation = .portrait
            XCTAssertLessThan(app.frame.width, width)
            checkText("original-text", courtyard)
            XCTAssertTrue(item("follow-link").isHittable, "The sidebar must not obscure the selection")
            record("03-portrait")
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        #endif
        app.terminate()
        launch()
        chooseFileAction("Export memories", identifier: "export-memories")
        checkText("export-entries", "2")
        checkText("export-links", "1")
        require(item("choose-location"), "export action")
        record("10-export")
        press(item("choose-location"))
        #if os(macOS)
        let panel = app.sheets["save-panel"]
        require(panel.buttons["OKButton"], "system export panel")
        checkText("saveAsNameTextField", "Memory")
        press(panel.buttons["CancelButton"])
        XCTAssertTrue(panel.waitForNonExistence(timeout: 10))
        #else
        // Files calls the action Move or Save depending on the OS and destination.
        let filename = app.textFields.matching(NSPredicate(format: "value BEGINSWITH %@", "Memory")).firstMatch
        // Files launches in a separate process and can take longer on a fresh simulator.
        require(filename, "file picker with the expected name", timeout: 90)
        let cancel = app.buttons["Cancel"].firstMatch
        if isPad && cancel.exists && cancel.isHittable {
            press(cancel)
        } else {
            // Compact Files sheets put Cancel in the overflow menu. Drag the sheet down.
            let bar = app.navigationBars["FullDocumentManagerViewControllerNavigationBar"]
            require(bar, "Files navigation bar")
            let start = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15))
            let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
            start.press(forDuration: 0.1, thenDragTo: bottom)
        }
        XCTAssertTrue(filename.waitForNonExistence(timeout: 30))
        #endif
        let closeExport = app.buttons.matching(identifier: "close-export").firstMatch
        press(closeExport)
        XCTAssertTrue(closeExport.waitForNonExistence(timeout: 10))
        let search = app.searchFields.firstMatch
        let rows = app.descendants(matching: .any).matching(identifier: "memory-row")
        press(search)
        search.typeText("benches")
        checkText("memory-row", reflection)
        XCTAssertEqual(rows.count, 2)
        for index in 0..<2 {
            let row = rows.element(boundBy: index)
            XCTAssertTrue(row.label.contains("Reflection"))
            XCTAssertTrue(row.label.contains(reflection))
            XCTAssertTrue(row.label.contains(index == 0 ? courtyard : bridge))
        }
        record("04-reflection")
        press(rows.firstMatch)
        checkText("original-text", courtyard)
        checkText("reflection-text", reflection)
        press(item("follow-link"))
        checkText("original-text", bridge)
        app.terminate()
        launch()
        press(search)
        search.typeText("reading group")
        require(rows.firstMatch, "search result")
        XCTAssertEqual(rows.count, 1)
        record("04-search")
        press(rows.firstMatch)
        #if os(iOS)
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 8))
        #endif
        checkText("original-text", bridge)
        checkText("reflection-text", reflection)
        press(item("remove-link"))
        #if os(macOS)
        // The Touch Bar also exposes both actions. Only the sheet can receive a mouse click.
        let confirmation = app.sheets.firstMatch
        #else
        let confirmation = app.alerts.firstMatch
        #endif
        press(confirmation.buttons["Cancel"])
        checkText("reflection-text", reflection)
        record("05-retained")
        press(item("remove-link"))
        press(confirmation.buttons["Remove"])
        XCTAssertTrue(item("follow-link").waitForNonExistence(timeout: 8))
        XCTAssertFalse(item("reflection-text").exists)
        checkText("original-text", bridge)
        app.terminate()
        launch()
        require(rows.firstMatch, "both saved originals")
        XCTAssertEqual(rows.count, 2)
        record("06-unlinked")
        press(rows.element(boundBy: 0))
        checkText("original-text", courtyard)
        XCTAssertFalse(item("follow-link").exists)
        #if os(macOS)
        app.typeKey("n", modifierFlags: .command)
        require(app.windows.element(boundBy: 1), "second window")
        let newWindow = app.windows.firstMatch
        press(newWindow.buttons.matching(identifier: "memory-row").element(boundBy: 1))
        let selections = app.staticTexts.matching(identifier: "original-text")
        require(selections.element(boundBy: 1), "independent selections")
        let texts = (0...1).map { content(selections.element(boundBy: $0)) }
        XCTAssertTrue(texts.contains { $0.contains(bridge) })
        XCTAssertTrue(texts.contains { $0.contains(courtyard) })
        record("07-second-window")
        #else
        app.terminate()
        launch()
        press(rows.element(boundBy: 1))
        checkText("original-text", bridge)
        XCTAssertFalse(item("follow-link").exists)
        #endif
    }
}
