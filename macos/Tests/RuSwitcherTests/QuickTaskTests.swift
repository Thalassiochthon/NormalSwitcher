import CryptoKit
import Foundation
import Darwin
import Testing
@testable import RuSwitcher

@Suite @MainActor
struct QuickTaskTests {
    private func withStore(_ body: (URL, SymmetricKey, QuickTaskStore) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("tasks.aesgcm")
        let key = SymmetricKey(size: .bits256)
        try body(url, key, QuickTaskStore(file: url) { _ in key })
    }

    @Test func encryptedRoundTripAndPrivatePermissions() throws {
        try withStore { url, key, store in
            #expect(try store.load().isEmpty)
            let task = QuickTask(text: "\n  \n  Купить кофе ☕️\nSecond line\n")
            #expect(task.title == "Купить кофе ☕️")
            #expect(task.detailPreview == "Second line")
            try store.save([task])
            let raw = try Data(contentsOf: url)
            #expect(raw.range(of: Data("Купить кофе".utf8)) == nil)
            let reopened = QuickTaskStore(file: url) { _ in key }
            #expect(try reopened.load() == [task])
            let permissions = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? NSNumber
            #expect(permissions?.intValue == 0o600)
        }
    }

    @Test func tamperedFileAndWrongKeyRemainUntouched() throws {
        try withStore { url, key, store in
            _ = try store.load()
            try store.save([QuickTask(text: "Original")])
            let raw = try Data(contentsOf: url)
            let wrong = QuickTaskStore(file: url) { _ in SymmetricKey(size: .bits256) }
            #expect(throws: (any Error).self) { try wrong.load() }
            #expect(try Data(contentsOf: url) == raw)
            var damaged = raw
            damaged[13] ^= 1
            try damaged.write(to: url)
            let reopened = QuickTaskStore(file: url) { _ in key }
            let model = QuickTasks(store: reopened)
            #expect(!model.add(QuickTask(text: "New")))
            #expect(model.errorMessage != nil)
            #expect(try Data(contentsOf: url) == damaged)
        }
    }

    @Test func lostKeyIsNotRegeneratedOnNextSave() throws {
        try withStore { url, key, store in
            _ = try store.load()
            try store.save([QuickTask(text: "Existing")])
            var missingKey = false
            var requests: [Bool] = []
            let reopened = QuickTaskStore(file: url) { create in
                requests.append(create)
                if missingKey { throw CocoaError(.fileReadNoPermission) }
                return key
            }
            let model = QuickTasks(store: reopened)
            model.reload()
            let original = try Data(contentsOf: url)
            missingKey = true
            #expect(!model.add(QuickTask(text: "Not saved")))
            #expect(requests == [false, false])
            #expect(model.tasks.count == 1)
            #expect(try Data(contentsOf: url) == original)
        }
    }

    @Test func anotherCopyCannotOverwriteNewerTasks() throws {
        try withStore { url, key, store in
            let first = QuickTasks(store: store)
            let second = QuickTasks(store: QuickTaskStore(file: url) { _ in key })
            first.reload()
            second.reload()
            let task = QuickTask(text: "First")
            #expect(first.add(task))
            #expect(!second.add(QuickTask(text: "Second")))
            #expect(second.errorMessage != nil)
            second.reload()
            #expect(second.tasks == [task])
            #expect(second.add(QuickTask(text: "Second")))
            let persisted = try QuickTaskStore(file: url, key: { _ in key }).load()
            #expect(persisted.count == 2)
        }
    }

    @Test func newEditorSavesOnFirstAttempt() throws {
        try withStore { url, key, store in
            let model = QuickTasks(store: store)
            let session = QuickTaskEditingSession.new(QuickTask(text: ""))
            var draft = session.task
            draft.title = "New task"
            #expect(session.save(draft, in: model))
            #expect(model.errorMessage == nil)
            let persisted = try QuickTaskStore(file: url, key: { _ in key }).load()
            #expect(persisted == [draft])
        }
    }

    @Test func staleEditorCannotResurrectDeletedTask() throws {
        try withStore { _, _, store in
            let model = QuickTasks(store: store)
            var task = QuickTask(text: "Original")
            #expect(model.add(task))
            let session = QuickTaskEditingSession.existing(task)
            #expect(model.delete(task.id))
            task.text = "Edited before Undo"
            #expect(!session.save(task, in: model))
            #expect(model.tasks.isEmpty)
            #expect(model.errorMessage != nil)
        }
    }

    @Test func editingPreservesLatestCompletionAndOtherTasks() throws {
        try withStore { _, _, store in
            let model = QuickTasks(store: store)
            var draft = QuickTask(text: "Original")
            #expect(model.add(draft))
            #expect(model.setCompleted(draft.id, to: true))
            let another = QuickTask(text: "Another")
            #expect(model.add(another))
            draft.title = "Renamed"
            #expect(model.edit(draft))
            #expect(model.tasks.first { $0.id == draft.id }?.completed == true)
            #expect(model.tasks.contains(another))
        }
    }

    @Test func failedWriteKeepsMemoryAndCanBeRetried() throws {
        try withStore { url, _, store in
            let model = QuickTasks(store: store)
            let initial = QuickTask(text: "Saved")
            #expect(model.add(initial))
            let lock = url.appendingPathExtension("lock")
            try FileManager.default.removeItem(at: lock)
            try FileManager.default.createDirectory(at: lock, withIntermediateDirectories: false)
            let next = QuickTask(text: "Retry me")
            #expect(!model.add(next))
            #expect(model.tasks == [initial])
            try FileManager.default.removeItem(at: lock)
            #expect(model.add(next))
            #expect(model.errorMessage == nil)
            #expect(model.tasks == [next, initial])
        }
    }
    @Test func busyWriterFailsWithoutBlockingInput() throws {
        try withStore { url, _, store in
            let model = QuickTasks(store: store)
            let initial = QuickTask(text: "Saved")
            #expect(model.add(initial))
            let descriptor = open(url.appendingPathExtension("lock").path, O_RDWR)
            #expect(descriptor >= 0)
            guard descriptor >= 0 else { return }
            defer { close(descriptor) }
            #expect(flock(descriptor, LOCK_EX | LOCK_NB) == 0)
            defer { flock(descriptor, LOCK_UN) }
            #expect(!model.add(QuickTask(text: "Busy")))
            #expect(model.tasks == [initial])
            #expect(model.errorMessage != nil)
        }
    }

    private func day(_ day: Int, month: Int = 11, year: Int = 2026) throws -> Date {
        try #require(QuickTaskSchedule.calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    @Test func priorTaskDecodesWithoutSchedulingFields() throws {
        let id = UUID()
        let encoded = Data("""
        {"id":"\(id)","title":"Existing","text":"Original notes","completed":false}
        """.utf8)
        let task = try JSONDecoder().decode(QuickTask.self, from: encoded)
        #expect(task.id == id)
        #expect(task.label == nil && task.schedule == nil && task.availableOn == nil)
        #expect(!task.isDeferred(on: .now))
    }

    @Test func postponingOneOccurrencePreservesScheduleAndHistory() throws {
        try withStore { url, key, store in
            let model = QuickTasks(store: store)
            let monday = try day(30)
            let tuesday = try day(1, month: 12)
            let thursday = try day(3, month: 12)
            let nextMonday = try day(7, month: 12)
            var task = QuickTask(text: "Orders")
            task.label = .init(tint: .blue, name: "TechBuy")
            task.schedule = .init(frequency: .weekly, start: monday, weekdays: [2, 5])
            #expect(model.add(task, today: monday))
            #expect(model.deferTask(task.id, until: tuesday, today: monday))
            let draft = try #require(model.tasks.first)
            #expect(draft.isDeferred(on: monday))
            #expect(!draft.isDeferred(on: tuesday))
            #expect(draft.schedule == task.schedule)
            // Editing from a stale sheet must preserve a newer deferral.
            #expect(model.deferTask(task.id, until: thursday, today: monday))
            var renamed = draft
            renamed.title = "New orders"
            #expect(model.edit(renamed, original: draft, today: monday))
            #expect(model.tasks.first?.availableOn == thursday)
            #expect(model.setCompleted(task.id, to: true, today: thursday))
            #expect(model.tasks.count == 2)
            #expect(model.tasks.first?.completedOccurrenceOn == thursday)
            #expect(model.tasks.last?.availableOn == nextMonday)
            #expect(model.tasks.last?.label == task.label)
            #expect(model.tasks.last?.schedule == task.schedule)
            #expect(try QuickTaskStore(file: url, key: { _ in key }).load() == model.tasks)
        }
    }

    @Test func intervalsAndMonthEndKeepOriginalAnchor() throws {
        let january = try day(31, month: 1, year: 2027)
        let february = try day(28, month: 2, year: 2027)
        let march = try day(31, month: 3, year: 2027)
        let monthly = QuickTaskSchedule(frequency: .monthly, start: january)
        #expect(monthly.next(after: january) == february)
        #expect(monthly.next(after: february) == march)

        let monday = try day(30)
        let thursday = try day(3, month: 12)
        let next = try day(14, month: 12)
        let weekly = QuickTaskSchedule(frequency: .weekly, start: monday, weekInterval: 2, weekdays: [2, 5])
        #expect(weekly.next(after: monday) == thursday)
        #expect(weekly.next(after: thursday) == next)
    }

    @Test func reorderingPersistsWithExistingTasks() throws {
        try withStore { url, key, store in
            let model = QuickTasks(store: store)
            let first = QuickTask(text: "First"), second = QuickTask(text: "Second"), third = QuickTask(text: "Third")
            #expect(model.add(first))
            #expect(model.add(second))
            #expect(model.add(third))
            #expect(model.move(first.id, relativeTo: third.id))
            #expect(model.move(first.id, relativeTo: second.id, after: true))
            let persisted = try QuickTaskStore(file: url, key: { _ in key }).load()
            #expect(persisted == [third, second, first])
        }
    }

    @Test func assistantCardRespectsTheLocalDayAndKeepsItsSuggestedTask() throws {
        let today = try day(30)
        let calendar = QuickTaskSchedule.calendar
        #expect(TaskAssistantCard.isDue(lastShown: nil, now: today, calendar: calendar))
        #expect(!TaskAssistantCard.isDue(lastShown: today, now: today.addingTimeInterval(60), calendar: calendar))
        #expect(TaskAssistantCard.isDue(lastShown: today, now: try day(1, month: 12), calendar: calendar))
        try withStore { _, _, store in
            let model = QuickTasks(store: store)
            #expect(model.assistantSuggestion() == nil)
            let first = QuickTask(text: "Suggested")
            let incoming = QuickTask(text: "Just captured")
            #expect(model.add(first))
            #expect(model.assistantSuggestion()?.id == first.id)
            #expect(model.add(incoming))
            var session = QuickTaskFocusSession(tasks: model.tasks, today: .now)
            session.prioritize(first.id)
            #expect(session.current(in: model.tasks, today: .now)?.id == first.id)
            session.advance(past: first.id)
            #expect(session.current(in: model.tasks, today: .now)?.id == incoming.id)
            #expect(model.setCompleted(incoming.id, to: true))
            #expect(model.assistantSuggestion()?.id == first.id)
        }
    }

    @Test func focusSessionSkipsOnlyForThisRoundAndCompletesRecurringTask() throws {
        try withStore { _, _, store in
            let model = QuickTasks(store: store)
            let today = try day(30)
            let tomorrow = try day(1, month: 12)
            let first = QuickTask(text: "First priority")
            var recurring = QuickTask(text: "Daily review")
            recurring.schedule = .init(frequency: .daily, start: today)
            var deferred = QuickTask(text: "Tomorrow's work")
            deferred.availableOn = tomorrow
            var completed = QuickTask(text: "Already done")
            completed.completed = true

            #expect(model.add(recurring, today: today))
            #expect(model.add(first, today: today))
            #expect(model.add(deferred, today: today))
            #expect(model.add(completed, today: today))
            var session = QuickTaskFocusSession(tasks: model.tasks, today: today)

            #expect(session.current(in: model.tasks, today: today)?.id == first.id)
            session.advance(past: first.id)
            #expect(model.tasks.first { $0.id == first.id } == first)
            #expect(session.current(in: model.tasks, today: today)?.id == recurring.id)
            #expect(model.setCompleted(recurring.id, to: true, today: today))
            session.advance(past: recurring.id)
            #expect(session.current(in: model.tasks, today: today) == nil)
            #expect(model.tasks.first { $0.id == recurring.id }?.availableOn == tomorrow)
            #expect(model.tasks.contains { $0.completed && $0.title == recurring.title })

            let nextRound = QuickTaskFocusSession(tasks: model.tasks, today: today)
            #expect(nextRound.current(in: model.tasks, today: today)?.id == first.id)
        }
    }

    @Test func focusSessionKeepsCurrentTaskWhileNewWorkArrivesAndAfterWriteFailure() throws {
        try withStore { url, _, store in
            let model = QuickTasks(store: store)
            let today = try day(30)
            let current = QuickTask(text: "In progress")
            #expect(model.add(current, today: today))
            let session = QuickTaskFocusSession(tasks: model.tasks, today: today)
            #expect(model.add(QuickTask(text: "Just captured"), today: today))
            let lock = url.appendingPathExtension("lock")
            try FileManager.default.removeItem(at: lock)
            try FileManager.default.createDirectory(at: lock, withIntermediateDirectories: false)
            #expect(!model.setCompleted(current.id, to: true, today: today))
            #expect(session.current(in: model.tasks, today: today)?.id == current.id)
        }
    }

}
