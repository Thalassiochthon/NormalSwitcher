import SwiftUI
import UniformTypeIdentifiers

enum QuickTaskEditingSession: Identifiable {
    case new(QuickTask)
    case existing(QuickTask)

    var id: UUID { task.id }

    var task: QuickTask {
        switch self {
        case .new(let task), .existing(let task): task
        }
    }

    @MainActor func save(_ draft: QuickTask, in model: QuickTasks) -> Bool {
        switch self {
        case .new: model.add(draft)
        case .existing(let original): model.edit(draft, original: original)
        }
    }
}

struct QuickTaskList: View {
    private enum Section: Hashable { case active, deferred, completed }

    @ObservedObject var model: QuickTasks
    @State private var section = Section.active
    @State private var today = Date.now
    @State private var query = ""
    @State private var selection: UUID?
    @State private var editing: QuickTaskEditingSession?
    @State private var postponing: QuickTask?
    @State private var focusSession: QuickTaskFocusSession?
    @State private var dropTarget: UUID?

    init(model: QuickTasks, openNext: Bool = false, suggestedID: UUID? = nil) {
        self.model = model
        if openNext {
            var session = QuickTaskFocusSession(tasks: model.tasks, today: .now)
            if let suggestedID { session.prioritize(suggestedID) }
            _focusSession = State(initialValue: session.isEmpty ? nil : session)
        }
    }

    private var visibleTasks: [QuickTask] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = model.tasks.filter { task in
            guard section == sectionFor(task) else { return false }
            return search.isEmpty || task.title.localizedStandardContains(search) ||
                task.text.localizedStandardContains(search) || task.label?.title.localizedStandardContains(search) == true
        }
        return section == .deferred
            ? filtered.sorted { ($0.availableOn ?? .distantPast) < ($1.availableOn ?? .distantPast) }
            : filtered
    }

    private func sectionFor(_ task: QuickTask) -> Section {
        if task.completed { return .completed }
        return task.isDeferred(on: today) ? .deferred : .active
    }

    var body: some View {
        let tasks = visibleTasks
        VStack(spacing: 10) {
            HStack {
                Picker(taskText("Status", "Статус"), selection: $section) {
                    Text(taskText("Active", "Активные")).tag(Section.active)
                    Text(taskText("Deferred", "Отложенные")).tag(Section.deferred)
                    Text(taskText("Completed", "Выполненные")).tag(Section.completed)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                Button {
                    editing = .new(QuickTask(text: ""))
                } label: {
                    Label(taskText("New Task", "Новая задача"), systemImage: "plus")
                }
            }
            TextField(taskText("Search tasks", "Поиск по задачам"), text: $query)
            if let message = model.errorMessage {
                HStack(alignment: .top) {
                    Text(message).font(.caption).foregroundStyle(.red)
                    Button(taskText("Retry", "Повторить")) { model.reload() }
                }
            }
            List(selection: $selection) {
                ForEach(tasks) { task in
                    taskRow(task, in: tasks)
                        .tag(task.id)
                }
            }
            .overlay {
                if tasks.isEmpty && model.errorMessage == nil {
                    VStack(spacing: 6) {
                        Text(emptyMessage)
                        if query.isEmpty && section == .active {
                            Text(taskText("Use New Task or add copied text from clipboard history.",
                                          "Создайте задачу здесь или добавьте текст из истории буфера."))
                                .font(.caption).multilineTextAlignment(.center).frame(maxWidth: 300)
                        }
                    }
                    .foregroundStyle(.secondary)
                    .allowsHitTesting(false)
                }
            }
            HStack {
                if section == .active {
                    Button(taskText("Where do I start?", "С чего начать?")) {
                        today = .now
                        let session = QuickTaskFocusSession(tasks: model.tasks, today: today)
                        if !session.isEmpty { focusSession = session }
                    }
                    .disabled(!model.tasks.contains { sectionFor($0) == .active })
                }
                Spacer()
                Button(taskText("Open", "Открыть")) {
                    if let task = tasks.first(where: { $0.id == selection }) { open(task) }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!tasks.contains(where: { $0.id == selection }))
            }
        }
        .padding(14)
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in today = .now }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in today = .now }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in today = .now }
        .sheet(item: $editing) { session in
            QuickTaskEditor(session: session, model: model) { saved in
                if let saved, let task = model.tasks.first(where: { $0.id == saved.id }) {
                    today = .now
                    section = sectionFor(task)
                    query = ""
                    selection = task.id
                }
                editing = nil
            }
        }
        .sheet(item: $postponing) { task in
            QuickTaskDelay(task: task, model: model) { postponing = nil }
        }
        .sheet(item: $focusSession) { session in
            QuickTaskFocusView(model: model, session: session, today: today) { focusSession = nil }
        }
    }

    private var emptyMessage: String {
        if !query.isEmpty { return taskText("No matching tasks", "Ничего не найдено") }
        switch section {
        case .active: return taskText("No active tasks", "Нет активных задач")
        case .deferred: return taskText("No deferred tasks", "Нет отложенных задач")
        case .completed: return taskText("No completed tasks", "Нет выполненных задач")
        }
    }

    private func taskRow(_ task: QuickTask, in tasks: [QuickTask]) -> some View {
        HStack(spacing: 8) {
            if section == .active {
                Image(systemName: "line.3.horizontal")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                    .help(taskText("Drag to reorder", "Перетащить задачу"))
                    .onDrag {
                        let provider = NSItemProvider()
                        provider.registerDataRepresentation(forTypeIdentifier: UTType.plainText.identifier, visibility: .ownProcess) { completion in
                            completion(Data(task.id.uuidString.utf8), nil)
                            return nil
                        }
                        return provider
                    }
            }
            if task.completedOccurrenceOn != nil {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.secondary)
                    .accessibilityLabel(taskText("Completed occurrence", "Выполнение по расписанию"))
            } else {
                Button {
                    model.setCompleted(task.id, to: !task.completed)
                } label: {
                    Image(systemName: task.completed ? "checkmark.circle.fill" : "circle")
                }
                .buttonStyle(.borderless)
                .disabled(section == .deferred)
                .accessibilityLabel(task.completed ? taskText("Reopen", "Вернуть в активные") :
                    taskText("Complete", "Завершить"))
            }
            Button {
                open(task)
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(task.title).lineLimit(1)
                    if !task.detailPreview.isEmpty {
                        Text(task.detailPreview).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(taskText("Open task", "Открыть задачу"))
            if task.schedule != nil {
                Image(systemName: "repeat")
                    .font(.caption).foregroundStyle(.secondary)
                    .accessibilityLabel(taskText("Repeats", "Повторяется"))
            }
            if let date = section == .deferred ? task.availableOn : task.completedOccurrenceOn {
                Text(date.formatted(.dateTime.day().month(.abbreviated)))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let label = task.label {
                Label {
                    Text(label.title).lineLimit(1)
                } icon: {
                    Circle().fill(label.tint.color).frame(width: 7, height: 7)
                }
                .font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: 95, alignment: .leading)
                .help(label.title)
            }
            Menu {
                taskActions(task, in: tasks)
            } label: {
                Image(systemName: "ellipsis")
                    .accessibilityLabel(taskText("Task actions", "Действия с задачей"))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .contextMenu { taskActions(task, in: tasks) }
        .background {
            if dropTarget == task.id {
                RoundedRectangle(cornerRadius: 5).fill(Color.accentColor.opacity(0.16))
            }
        }
        .onDrop(of: section == .active ? [UTType.plainText] : [], isTargeted: Binding(
            get: { dropTarget == task.id },
            set: { targeted in
                if targeted { dropTarget = task.id }
                else if dropTarget == task.id { dropTarget = nil }
            }
        )) { providers in
            guard let provider = providers.first else { return false }
            let positions = tasks.map(\.id)
            let targetID = task.id
            provider.loadDataRepresentation(forTypeIdentifier: UTType.plainText.identifier) { data, _ in
                guard let data, let string = String(data: data, encoding: .utf8),
                      let id = UUID(uuidString: string),
                      let origin = positions.firstIndex(of: id),
                      let target = positions.firstIndex(of: targetID)
                else { return }
                Task { @MainActor in model.move(id, relativeTo: targetID, after: origin < target) }
            }
            return true
        }
    }

    @ViewBuilder private func taskActions(_ task: QuickTask, in tasks: [QuickTask]) -> some View {
        Button(taskText("Edit", "Редактировать")) { open(task) }
        if !task.completed {
            Button(taskText("Defer…", "Отложить…")) { postponing = task }
            if section == .deferred {
                Button(taskText("Bring back today", "Вернуть на сегодня")) {
                    model.deferTask(task.id, until: nil)
                }
            }
            if section == .active, let index = tasks.firstIndex(where: { $0.id == task.id }) {
                if index > 0 {
                    Button(taskText("Move to Top", "В начало списка")) {
                        model.move(task.id, relativeTo: tasks[0].id)
                    }
                    Button(taskText("Move Up", "Поднять выше")) {
                        model.move(task.id, relativeTo: tasks[index - 1].id)
                    }
                }
                if index + 1 < tasks.count {
                    Button(taskText("Move Down", "Опустить ниже")) {
                        model.move(task.id, relativeTo: tasks[index + 1].id, after: true)
                    }
                }
            }
        }
    }

    private func open(_ task: QuickTask) {
        selection = task.id
        editing = .existing(task)
    }
}

extension QuickTaskLabel.Tint {
    var color: Color {
        switch self {
        case .orange: .orange
        case .blue: .blue
        case .green: .green
        case .purple: .purple
        case .red: .red
        case .gray: .gray
        }
    }
}
