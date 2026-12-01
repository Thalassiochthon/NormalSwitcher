import AppKit
import SwiftUI

@MainActor
final class TaskAssistantCard {
    private var panel: NSPanel?
    private var dismissal: DispatchWorkItem?

    static func isDue(lastShown: Date?, now: Date = .now, calendar: Calendar = .autoupdatingCurrent) -> Bool {
        guard let lastShown else { return true }
        return !calendar.isDate(lastShown, inSameDayAs: now)
    }

    func show(title: String?, anchor: NSWindow?, open: @escaping () -> Void) -> Bool {
        let screen = anchor?.screen ?? NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        guard let frame = screen?.visibleFrame else { return false }
        close()
        let width: CGFloat = min(320, frame.width - 16)
        let x = min(frame.maxX - width - 8, max(frame.minX + 8, (anchor?.frame.midX ?? frame.maxX) - width / 2))
        let rect = NSRect(x: x, y: frame.maxY - 112, width: width, height: 104)
        let card = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        card.level = .floating
        card.hidesOnDeactivate = false
        card.becomesKeyOnlyIfNeeded = true
        card.backgroundColor = .clear
        card.isOpaque = false
        card.hasShadow = true
        card.isReleasedWhenClosed = false
        card.contentView = NSHostingView(rootView: VStack(alignment: .leading, spacing: 6) {
            Text(taskText("Task assistant", "Ассистент задач")).font(.caption).foregroundStyle(.secondary)
            Text(title ?? taskText("Your next task will appear here", "Здесь появится ближайшая задача"))
                .font(.headline).lineLimit(1)
            HStack {
                Button(taskText("Open", "Открыть")) { [weak self] in self?.close(); open() }
                Button(taskText("Dismiss", "Скрыть")) { [weak self] in self?.close() }
            }
        }.padding(12).frame(width: width, height: 104, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12)))
        panel = card
        card.orderFrontRegardless()
        let work = DispatchWorkItem { [weak self] in self?.close() }
        dismissal = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: work)
        return true
    }

    func close() {
        dismissal?.cancel()
        dismissal = nil
        panel?.orderOut(nil)
        panel = nil
    }
}
