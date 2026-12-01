import AppKit
import Testing
@testable import RuSwitcher

@Suite(.serialized) @MainActor
struct ClipboardHistoryWindowTests {
    private func descendants(_ view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(descendants)
    }

    @Test func quickListCanAddExactTextAndSearchOlderEntries() throws {
        _ = NSApplication.shared
        let entries = (0..<30).map { "Entry \($0)\nFull text 👋" }
        var captured: String?
        var pasted: String?
        let controller = ClipboardHistoryWindow(entries: entries.map(ClipboardEntry.text), storageFailed: false,
            emptyMessage: "Empty", onAddTask: { captured = $0 }, onRetry: {}, onClear: {}) { pasted = $0.text }
        defer { controller.close() }
        let panel = try #require(controller.window)
        panel.layoutIfNeeded()
        let views = descendants(try #require(panel.contentView))
        let table = try #require(views.compactMap { $0 as? NSTableView }.first)
        let search = try #require(views.compactMap { $0 as? NSSearchField }.first)
        #expect(table.numberOfRows == 8)
        table.selectRowIndexes(IndexSet(integer: 4), byExtendingSelection: false)
        let add = try #require(views.compactMap { $0 as? NSButton }.first {
            $0.action == NSSelectorFromString("addSelectedToTasks")
        })
        add.performClick(nil)
        #expect(captured == entries[4])
        #expect(pasted == nil)

        search.stringValue = "Entry 25"
        #expect(NSApp.sendAction(try #require(search.action), to: search.target, from: search))
        #expect(table.numberOfRows == 1)
        #expect(controller.control(search, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:))))
        #expect(pasted == entries[25])
        #expect(!panel.styleMask.contains(.resizable))
    }

    @Test func allEntriesToggleAndRefreshPreserveSelection() throws {
        _ = NSApplication.shared
        let entries = (0..<30).map { "Entry \($0)" }
        var captured: String?
        let controller = ClipboardHistoryWindow(entries: entries.map(ClipboardEntry.text), storageFailed: false,
            emptyMessage: "Empty", onAddTask: { captured = $0 }, onRetry: {}, onClear: {}) { _ in }
        defer { controller.close() }
        let views = descendants(try #require(controller.window?.contentView))
        let table = try #require(views.compactMap { $0 as? NSTableView }.first)
        let all = try #require(views.compactMap { $0 as? NSButton }.first {
            $0.action == NSSelectorFromString("filterChanged")
        })
        all.performClick(nil)
        #expect(table.numberOfRows == 30)
        table.selectRowIndexes(IndexSet(integer: 20), byExtendingSelection: false)
        controller.update(entries: [.text("New")] + entries.map(ClipboardEntry.text), storageFailed: true)
        let add = try #require(views.compactMap { $0 as? NSButton }.first {
            $0.action == NSSelectorFromString("addSelectedToTasks")
        })
        add.performClick(nil)
        #expect(captured == entries[20])
        all.performClick(nil)
        #expect(table.numberOfRows == 8)
    }

    @Test func typoSliderWorksFromTheCorrectionPage() throws {
        _ = NSApplication.shared
        let settings = SettingsManager.shared
        let savedLimit = settings.typoStrength, savedEnabled = settings.fixTypos
        defer { settings.typoStrength = savedLimit; settings.fixTypos = savedEnabled }
        settings.fixTypos = false
        settings.typoStrength = 2
        let controller = SettingsWindowController()
        let window = controller.makeWindow()
        defer { window.close() }
        let root = try #require(window.contentView)
        let table = try #require(descendants(root).compactMap { $0 as? NSTableView }.first)
        table.selectRowIndexes([1], byExtendingSelection: false)
        window.layoutIfNeeded()
        let disclosure = try #require(descendants(root).compactMap { $0 as? NSButton }.first {
            $0.title.contains(L10n.settingsGroupTextEdits)
        })
        disclosure.performClick(nil)
        window.layoutIfNeeded()
        let controls = descendants(root)
        let slider = try #require(controls.compactMap { $0 as? NSSlider }.first)
        let toggle = try #require(controls.compactMap { $0 as? NSButton }.first {
            $0.action == NSSelectorFromString("fixTyposChanged:")
        })
        #expect(!slider.isEnabled && slider.integerValue == 2)
        toggle.performClick(nil)
        #expect(settings.fixTypos && slider.isEnabled)
        for level in [1, 2, 3] {
            slider.integerValue = level
            #expect(slider.sendAction(slider.action, to: slider.target))
            #expect(settings.typoStrength == level)
            #expect(controls.compactMap { $0 as? NSTextField }.contains { $0.stringValue == L10n.typoLimit(level) })
        }
        toggle.performClick(nil)
        #expect(!settings.fixTypos && !slider.isEnabled && settings.typoStrength == 3)
    }

    @Test func taskSettingsExposeBothShortcutsAndOpenAction() throws {
        _ = NSApplication.shared
        let controller = SettingsWindowController()
        var opened = false
        controller.onOpenTasks = { opened = true }
        let window = controller.makeWindow()
        defer { window.close() }
        let root = try #require(window.contentView)
        window.layoutIfNeeded()
        let table = try #require(descendants(root).compactMap { $0 as? NSTableView }.first)
        #expect(table.numberOfRows == 8)
        let search = try #require(descendants(root).compactMap { $0 as? NSSearchField }.first)
        search.stringValue = L10n.settingsTabClipboard
        search.delegate?.controlTextDidChange?(Notification(name: NSControl.textDidChangeNotification, object: search))
        #expect(table.numberOfRows == 1)
        window.layoutIfNeeded()
        let clipboardButtons = descendants(root).compactMap { $0 as? NSButton }
        #expect(clipboardButtons.contains { $0.action == NSSelectorFromString("clipboardHistoryChanged:") })
        #expect(!clipboardButtons.contains { $0.action == NSSelectorFromString("openTasksFromSettings") })
        search.stringValue = taskText("Tasks", "Задачи")
        search.delegate?.controlTextDidChange?(Notification(name: NSControl.textDidChangeNotification, object: search))
        #expect(table.numberOfRows == 1)
        window.layoutIfNeeded()
        let buttons = descendants(root).compactMap { $0 as? NSButton }
        #expect(!buttons.contains { $0.action == NSSelectorFromString("clipboardHistoryChanged:") })
        let enabled = buttons.filter { $0.action == NSSelectorFromString("taskShortcutEnabledChanged:") }
        let record = buttons.filter { $0.action == NSSelectorFromString("recordTaskShortcut:") }
        #expect(enabled.count == 2)
        #expect(record.count == 2)
        let badge = try #require(buttons.first { $0.action == NSSelectorFromString("assistantBadgeChanged:") })
        let card = try #require(buttons.first { $0.action == NSSelectorFromString("assistantCardChanged:") })
        let preview = try #require(buttons.first { $0.action == NSSelectorFromString("previewCard") })
        let settings = SettingsManager.shared
        let savedBadge = settings.assistantBadge
        let savedCard = settings.assistantCard
        defer { settings.assistantBadge = savedBadge; settings.assistantCard = savedCard }
        var previewed = false
        controller.previewAssistantCard = { previewed = true }
        for badgeOn in [false, true] {
            for cardOn in [false, true] {
                badge.state = badgeOn ? .on : .off
                card.state = cardOn ? .on : .off
                _ = badge.sendAction(badge.action, to: badge.target)
                _ = card.sendAction(card.action, to: card.target)
                #expect(settings.assistantBadge == badgeOn)
                #expect(settings.assistantCard == cardOn)
                #expect(preview.isEnabled == cardOn)
            }
        }
        preview.performClick(nil)
        #expect(previewed)
        let open = try #require(buttons.first { $0.action == NSSelectorFromString("openTasksFromSettings") })
        open.performClick(nil)
        #expect(opened)
        #expect(window.styleMask.contains(.resizable))
        search.stringValue = ""
        search.delegate?.controlTextDidChange?(Notification(name: NSControl.textDidChangeNotification, object: search))
        table.selectRowIndexes([3], byExtendingSelection: false)
        window.layoutIfNeeded()
        let position = try #require(descendants(root).compactMap { $0 as? NSPopUpButton }.first {
            $0.action == NSSelectorFromString("caretPanelPositionChanged:")
        })
        #expect(table.visibleRect.height >= table.rowHeight * 7)
        #expect(search.visibleRect.width > 60)
        let caretCell = try #require(table.view(atColumn: 0, row: 3, makeIfNecessary: true) as? NSTableCellView)
        #expect(caretCell.textField?.stringValue == taskText("Caret panel", "Плашка у курсора"))
        let picker = try #require(descendants(root).compactMap { $0 as? NSSegmentedControl }.first {
            $0.action == NSSelectorFromString("caretThemeChanged:")
        })
        let sample = try #require(descendants(root).compactMap { $0 as? CaretBadgeView }.first)
        let savedTheme = settings.caretPanelTheme
        defer { settings.caretPanelTheme = savedTheme }
        var updates = 0
        controller.onCaretFlagChanged = { _ in updates += 1 }
        for (index, theme) in CaretPanelTheme.allCases.enumerated() {
            picker.selectedSegment = index
            _ = picker.sendAction(picker.action, to: picker.target)
            #expect(settings.caretPanelTheme == theme)
            #expect(sample.theme == theme)
        }
        #expect(updates == 3)
        #expect(position.numberOfItems == 5)
        #expect(position.visibleRect.width > 0)
        #expect(position.visibleRect.height > 0)
    }
}
