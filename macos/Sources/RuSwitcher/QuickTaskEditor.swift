import SwiftUI

struct QuickTaskEditor: View {
    @State private var task: QuickTask
    private let session: QuickTaskEditingSession
    @ObservedObject var model: QuickTasks
    let close: (QuickTask?) -> Void
    @FocusState private var titleFocused: Bool
    @State private var showDetails: Bool
    @State private var confirmDelete = false
    @State private var confirmDiscard = false

    init(session: QuickTaskEditingSession, model: QuickTasks, close: @escaping (QuickTask?) -> Void) {
        _task = State(initialValue: session.task)
        _showDetails = State(initialValue: session.task.label != nil || session.task.schedule != nil ||
            session.task.isDeferred(on: .now))
        self.session = session
        self.model = model
        self.close = close
    }

    private var isDirty: Bool { task != session.task }
    private var canSave: Bool {
        !task.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && task.schedule?.isValid != false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField(taskText("Title", "Название"), text: $task.title)
                .focused($titleFocused)
                .onSubmit(save)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    TextEditor(text: $task.text)
                        .accessibilityLabel(taskText("Task text", "Текст задачи"))
                        .frame(height: showDetails ? 80 : 130)
                        .border(.secondary.opacity(0.3))
                    DisclosureGroup(taskText("Label and schedule", "Метка и расписание"), isExpanded: $showDetails) {
                        VStack(alignment: .leading, spacing: 10) {
                            labelPicker
                            if !task.completed {
                                Divider()
                                scheduleFields
                            }
                        }
                        .padding(.top, 8)
                    }
                }.padding(2)
            }
            .frame(height: showDetails ? 292 : 168)
            if let message = model.errorMessage {
                Text(message).font(.caption).foregroundStyle(.red)
                Button(taskText("Reload saved tasks", "Обновить сохранённые задачи")) { model.reload() }
            }
            HStack {
                if model.tasks.contains(where: { $0.id == task.id }) {
                    Button(taskText("Delete", "Удалить"), role: .destructive) { confirmDelete = true }
                }
                Spacer()
                Button(L10n.commonCancel) {
                    if isDirty { confirmDiscard = true } else { close(nil) }
                }.keyboardShortcut(.cancelAction)
                Button(taskText("Save", "Сохранить"), action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
            }
        }
        .padding(16)
        .frame(width: 475)
        .onAppear { titleFocused = true }
        .interactiveDismissDisabled(isDirty)
        .confirmationDialog(taskText("Discard changes?", "Закрыть без сохранения?"),
                            isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button(taskText("Discard", "Не сохранять"), role: .destructive) { close(nil) }
            Button(taskText("Keep Editing", "Продолжить редактирование"), role: .cancel) {}
        }
        .confirmationDialog(taskText("Delete this task?", "Удалить эту задачу?"),
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(taskText("Delete", "Удалить"), role: .destructive) {
                if model.delete(task.id) { close(nil) }
            }
        }
    }

    private var labelPicker: some View {
        let saved = Set(model.tasks.compactMap(\.label)).filter { !$0.name.isEmpty }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        return HStack {
            Menu {
                Button(taskText("No label", "Без метки")) { task.label = nil }
                ForEach(QuickTaskLabel.Tint.allCases) { tint in
                    Button(tint.title) { task.label = QuickTaskLabel(tint: tint, name: "") }
                }
                if !saved.isEmpty { Divider() }
                ForEach(saved, id: \.self) { label in
                    Button("\(label.title) · \(label.tint.title)") { task.label = label }
                }
            } label: {
                HStack {
                    if let tint = task.label?.tint {
                        Circle().fill(tint.color).frame(width: 8, height: 8)
                    }
                    Text(task.label?.title ?? taskText("No label", "Без метки")).lineLimit(1)
                }
            }
            .fixedSize()
            .accessibilityLabel(taskText("Label", "Метка"))
            if task.label != nil {
                TextField(taskText("Label name (optional)", "Название метки (необязательно)"),
                          text: Binding(get: { task.label?.name ?? "" }, set: {
                              task.label?.name = String($0.prefix(32))
                          }))
            }
        }
    }

    @ViewBuilder private var scheduleFields: some View {
        Picker(taskText("Repeat", "Повтор"), selection: Binding(
            get: { task.schedule?.frequency },
            set: { frequency in
                guard let frequency else {
                    task.schedule = nil
                    task.availableOn = nil
                    return
                }
                let start = task.schedule?.start ?? task.availableOn ?? .now
                var schedule = task.schedule ?? QuickTaskSchedule(frequency: frequency, start: start,
                    weekdays: [QuickTaskSchedule.calendar.component(.weekday, from: start)])
                schedule.frequency = frequency
                task.schedule = schedule
            }
        )) {
            Text(taskText("No repeat", "Без повтора")).tag(nil as QuickTaskSchedule.Frequency?)
            ForEach(QuickTaskSchedule.Frequency.allCases) { frequency in
                Text(frequency.title).tag(Optional(frequency))
            }
        }
        if let schedule = task.schedule {
            DatePicker(taskText("Schedule starts", "Начало расписания"), selection: Binding(
                get: { task.schedule?.start ?? .now }, set: { task.schedule?.start = $0 }
            ), displayedComponents: .date)
            if schedule.frequency == .weekly {
                Stepper(value: Binding(get: { task.schedule?.weekInterval ?? 1 },
                                       set: { task.schedule?.weekInterval = $0 }), in: 1...52) {
                    Text(taskText("Interval in weeks", "Интервал в неделях") + " · \(schedule.weekInterval)")
                }
                HStack(spacing: 5) {
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                        let calendar = QuickTaskSchedule.calendar
                        Toggle(calendar.shortWeekdaySymbols[day - 1], isOn: Binding(
                            get: { task.schedule?.weekdays.contains(day) == true },
                            set: { selected in
                                if selected { task.schedule?.weekdays.insert(day) }
                                else { task.schedule?.weekdays.remove(day) }
                            }
                        ))
                        .toggleStyle(.button)
                        .help(calendar.weekdaySymbols[day - 1])
                    }
                }
            }
            if let next = schedule.next(onOrAfter: .now) {
                let date = schedule == session.task.schedule ? (task.availableOn ?? next) : next
                Text(taskText("Next appearance", "Ближайшее появление") + " · " +
                     date.formatted(.dateTime.weekday(.short).day().month(.abbreviated)))
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text(taskText("Select at least one day", "Выберите хотя бы один день"))
                    .font(.caption).foregroundStyle(.secondary)
            }
        } else {
            Toggle(taskText("Show on a date", "Показать в выбранный день"), isOn: Binding(
                get: { task.availableOn != nil }, set: { task.availableOn = $0 ? .now : nil }
            ))
            if task.availableOn != nil {
                DatePicker(taskText("Appearance date", "Дата появления"), selection: Binding(
                    get: { task.availableOn ?? .now }, set: { task.availableOn = $0 }
                ), displayedComponents: .date)
            }
        }
    }

    private func save() {
        guard canSave else { return }
        task.title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        task.label?.name = task.label?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if session.save(task, in: model) { close(task) }
    }
}

struct QuickTaskDelay: View {
    let task: QuickTask
    @ObservedObject var model: QuickTasks
    let close: () -> Void
    @State private var date = tomorrow

    private static var tomorrow: Date {
        let calendar = QuickTaskSchedule.calendar
        return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now)) ?? .now
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(taskText("Defer Task", "Отложить задачу")).font(.headline)
            Text(task.title).lineLimit(2)
            HStack {
                Button(taskText("Tomorrow", "На завтра")) { date = Self.tomorrow }
                Button(taskText("Next Monday", "На понедельник")) {
                    let calendar = QuickTaskSchedule.calendar
                    let weekday = calendar.component(.weekday, from: .now)
                    date = calendar.date(byAdding: .day, value: 7 - (weekday + 5) % 7,
                                         to: calendar.startOfDay(for: .now)) ?? Self.tomorrow
                }
            }
            DatePicker(taskText("Return date", "Дата возвращения"), selection: $date,
                       in: Self.tomorrow..., displayedComponents: .date)
            if let next = task.schedule?.next(after: date) {
                Text(taskText("Following scheduled date", "Следующее выполнение по расписанию") + " · " +
                     next.formatted(.dateTime.weekday(.short).day().month(.abbreviated)))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let message = model.errorMessage {
                Text(message).font(.caption).foregroundStyle(.red)
                Button(taskText("Retry", "Повторить")) { model.reload() }
            }
            HStack {
                Spacer()
                Button(L10n.commonCancel, action: close).keyboardShortcut(.cancelAction)
                Button(taskText("Defer", "Отложить")) {
                    if model.deferTask(task.id, until: date) { close() }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 410)
    }
}
