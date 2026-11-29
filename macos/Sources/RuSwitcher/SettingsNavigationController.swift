import AppKit

@MainActor
final class SettingsNavigationController: NSSplitViewController, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    struct Page {
        let title: String
        let symbol: String
        let content: NSView
    }

    private let pages: [Page]
    private var matches: [Int]
    private var selectedPage = 0
    private let list = NSTableView()
    private let search = NSSearchField()
    private let heading = NSTextField(labelWithString: "")
    private let body = NSView()
    private let empty = NSTextField(labelWithString: taskText("No matching sections", "Разделы не найдены"))

    init(_ pages: [Page]) {
        self.pages = pages
        matches = Array(pages.indices)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        splitView.isVertical = true
        splitView.dividerStyle = .thin
        let sidebar = NSViewController()
        sidebar.view = NSView()
        search.placeholderString = taskText("Find a section", "Найти раздел")
        search.setAccessibilityLabel(search.placeholderString)
        search.delegate = self
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        list.addTableColumn(NSTableColumn(identifier: .init("section")))
        list.headerView = nil
        list.style = .sourceList
        list.rowHeight = 32
        list.intercellSpacing = NSSize(width: 0, height: 3)
        list.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        list.allowsEmptySelection = false
        list.dataSource = self
        list.delegate = self
        list.setAccessibilityLabel(L10n.settingsTitle)
        scroll.documentView = list
        for view in [search, scroll] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            sidebar.view.addSubview(view)
        }
        NSLayoutConstraint.activate([
            search.topAnchor.constraint(equalTo: sidebar.view.safeAreaLayoutGuide.topAnchor, constant: 12),
            search.leadingAnchor.constraint(equalTo: sidebar.view.leadingAnchor, constant: 12),
            search.trailingAnchor.constraint(equalTo: sidebar.view.trailingAnchor, constant: -12),
            scroll.topAnchor.constraint(equalTo: search.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: sidebar.view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: sidebar.view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: sidebar.view.bottomAnchor),
        ])
        let item = NSSplitViewItem(sidebarWithViewController: sidebar)
        item.minimumThickness = 185
        item.maximumThickness = 240
        item.preferredThicknessFraction = 0.23
        item.canCollapse = false
        addSplitViewItem(item)

        let detail = NSViewController()
        detail.view = NSView()
        heading.font = .systemFont(ofSize: 20, weight: .bold)
        for view in [heading, body] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            detail.view.addSubview(view)
        }
        NSLayoutConstraint.activate([
            heading.topAnchor.constraint(equalTo: detail.view.safeAreaLayoutGuide.topAnchor, constant: 17),
            heading.leadingAnchor.constraint(equalTo: detail.view.leadingAnchor, constant: 24),
            body.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: 4),
            body.leadingAnchor.constraint(equalTo: detail.view.leadingAnchor),
            body.trailingAnchor.constraint(equalTo: detail.view.trailingAnchor),
            body.bottomAnchor.constraint(equalTo: detail.view.bottomAnchor),
        ])
        let detailItem = NSSplitViewItem(viewController: detail)
        detailItem.minimumThickness = 550
        addSplitViewItem(detailItem)
        list.reloadData()
        list.selectRowIndexes([0], byExtendingSelection: false)
        displaySelection()
    }

    func numberOfRows(in tableView: NSTableView) -> Int { matches.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let page = pages[matches[row]]
        let icon = NSImageView(image: NSImage(systemSymbolName: page.symbol, accessibilityDescription: nil) ?? NSImage())
        icon.contentTintColor = .secondaryLabelColor
        icon.widthAnchor.constraint(equalToConstant: 18).isActive = true
        let name = NSTextField(labelWithString: page.title)
        name.lineBreakMode = .byTruncatingTail
        let cell = NSTableCellView()
        cell.textField = name
        cell.imageView = icon
        for view in [icon, name] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(view)
        }
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
            icon.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            name.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 8),
            name.trailingAnchor.constraint(lessThanOrEqualTo: cell.trailingAnchor),
            name.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }

    func controlTextDidChange(_ notification: Notification) {
        let query = search.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let previous = selectedPage
        matches = pages.indices.filter { query.isEmpty || pages[$0].title.localizedCaseInsensitiveContains(query) }
        list.reloadData()
        if !matches.isEmpty {
            list.selectRowIndexes([matches.firstIndex(of: previous) ?? 0], byExtendingSelection: false)
        }
        displaySelection()
    }

    func tableViewSelectionDidChange(_ notification: Notification) { displaySelection() }

    private func displaySelection() {
        body.subviews.forEach { $0.removeFromSuperview() }
        guard matches.indices.contains(list.selectedRow) else {
            heading.stringValue = ""
            empty.translatesAutoresizingMaskIntoConstraints = false
            body.addSubview(empty)
            NSLayoutConstraint.activate([
                empty.centerXAnchor.constraint(equalTo: body.centerXAnchor),
                empty.centerYAnchor.constraint(equalTo: body.centerYAnchor),
            ])
            return
        }
        selectedPage = matches[list.selectedRow]
        let page = pages[selectedPage]
        heading.stringValue = page.title
        let view = page.content
        view.translatesAutoresizingMaskIntoConstraints = false
        body.addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: body.topAnchor),
            view.leadingAnchor.constraint(equalTo: body.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: body.trailingAnchor),
            view.bottomAnchor.constraint(equalTo: body.bottomAnchor),
        ])
    }
}
