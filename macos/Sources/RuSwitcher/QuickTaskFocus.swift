import SwiftUI

struct QuickTaskFocusSession: Identifiable {
    let id = UUID()
    private var remaining: ArraySlice<UUID>

    init(tasks: [QuickTask], today: Date) {
        remaining = tasks.filter { !$0.completed && !$0.isDeferred(on: today) }.map(\.id)[...]
    }

    mutating func prioritize(_ id: UUID) {
        guard let index = remaining.firstIndex(of: id) else { return }
        remaining.remove(at: index)
        remaining.insert(id, at: remaining.startIndex)
    }

    var isEmpty: Bool { remaining.isEmpty }

    func current(in tasks: [QuickTask], today: Date) -> QuickTask? {
        let active = Dictionary(uniqueKeysWithValues: tasks.lazy
            .filter { !$0.completed && !$0.isDeferred(on: today) }
            .map { ($0.id, $0) })
        return remaining.lazy.compactMap { active[$0] }.first
    }

    mutating func advance(past task: UUID) {
        guard let index = remaining.firstIndex(of: task) else { return }
        remaining = remaining[remaining.index(after: index)...]
    }
}

struct QuickTaskFocusView: View {
    @ObservedObject var model: QuickTasks
    @State var session: QuickTaskFocusSession
    let today: Date
    let close: () -> Void

    var body: some View {
        let task = session.current(in: model.tasks, today: today)
        VStack(alignment: .leading, spacing: 16) {
            if let task {
                VStack(alignment: .leading, spacing: 8) {
                    Text(task.title)
                        .font(.title2.weight(.semibold))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    if !task.detailPreview.isEmpty {
                        Text(task.detailPreview)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                Text(taskText("You've reached the end of this round.", "На этот заход задачи закончились."))
                    .font(.headline)
            }
            if let message = model.errorMessage {
                VStack(alignment: .leading, spacing: 6) {
                    Text(message).font(.caption).foregroundStyle(.red)
                    Button(taskText("Reload tasks", "Обновить список")) { model.reload() }
                }
            }
            HStack(spacing: 10) {
                Button(task == nil ? taskText("Back to Tasks", "Вернуться к задачам") : taskText("Finish", "Закончить"),
                       action: close)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                if let task {
                    Button(taskText("Skip", "Пропустить")) { session.advance(past: task.id) }
                    Button(taskText("Done → next", "Готово → следующая")) {
                        if model.setCompleted(task.id, to: true) {
                            session.advance(past: task.id)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(22)
        .frame(width: 440)
    }
}
