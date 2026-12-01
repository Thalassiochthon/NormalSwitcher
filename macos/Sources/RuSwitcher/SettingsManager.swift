import Foundation
import ServiceManagement

enum CaretPanelPosition: String {
    case automatic, aboveLeft, aboveRight, belowLeft, belowRight
}

/// Централизованное хранение настроек через UserDefaults
/// Настройки приложения. Свойства thread-safe через UserDefaults.
final class SettingsManager: @unchecked Sendable {
    static let shared = SettingsManager()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let clipboardHistoryEnabled = "com.antonjas.normalswitcher.clipboardHistory.enabled"
        static let clipboardHistoryPersistent = "com.antonjas.normalswitcher.clipboardHistory.persistent"
        static let clipboardImageLimit = "com.antonjas.normalswitcher.clipboardHistory.imageLimit"
        static let clipboardHistoryShortcut = "com.antonjas.normalswitcher.clipboardHistory.shortcut"
        static let autoSwitch = "com.ruswitcher.autoSwitch"
        static let layout1ID = "com.ruswitcher.layout1ID"
        static let layout2ID = "com.ruswitcher.layout2ID"
        static let debugLog = "com.ruswitcher.debugLog"
        static let skippedVersion = "com.ruswitcher.skippedVersion"
        static let lastUpdateCheck = "com.ruswitcher.lastUpdateCheck"
        static let launchAtLogin = "com.ruswitcher.launchAtLogin"
        static let checkUpdatesEnabled = "com.ruswitcher.checkUpdatesEnabled"
        static let betaChannelEnabled = "com.ruswitcher.betaChannelEnabled"
        static let interfaceLanguage = "com.ruswitcher.interfaceLanguage"
        static let permissionsPrompted = "com.ruswitcher.permissionsPrompted"
        static let launchAtLoginAsked = "com.ruswitcher.launchAtLoginAsked"
        static let perAppLayout = "com.ruswitcher.perAppLayout"
        static let triggerKey = "com.ruswitcher.triggerKey"
        static let triggerRightOnly = "com.ruswitcher.triggerRightOnly"
        static let triggerDoubleTap = "com.ruswitcher.triggerDoubleTap"
        static let switchHotkey = "com.ruswitcher.switchHotkey"
        static let switchDoubleTap = "com.ruswitcher.switchDoubleTap"
        static let switchRightOnly = "com.ruswitcher.switchRightOnly"
        static let caseHotkey = "com.ruswitcher.caseHotkey"       // issue #29
        static let caseDoubleTap = "com.ruswitcher.caseDoubleTap"
        static let caseRightOnly = "com.ruswitcher.caseRightOnly"
        // 3.5: сторона «только левая» (правая — прежние *RightOnly) и новые хоткеи
        static let triggerLeftOnly = "com.ruswitcher.triggerLeftOnly"
        static let switchLeftOnly = "com.ruswitcher.switchLeftOnly"
        static let caseLeftOnly = "com.ruswitcher.caseLeftOnly"
        static func hotkeyKey(_ slot: String) -> String { "com.ruswitcher.hotkey.\(slot).key" }
        static func hotkeySide(_ slot: String) -> String { "com.ruswitcher.hotkey.\(slot).side" }
        static func hotkeyDouble(_ slot: String) -> String { "com.ruswitcher.hotkey.\(slot).double" }
        static let autoConvert = "com.ruswitcher.autoConvert"
        static let smartConversion = "com.ruswitcher.smartConversion"
        static let convertByText = "com.ruswitcher.convertByText"
        static let convertWholeLine = "com.ruswitcher.convertWholeLine"
        static let remoteDesktopMode = "com.ruswitcher.remoteDesktopMode"
        static let showRemoteDesktopBeta = "com.ruswitcher.showRemoteDesktopBeta"
        static let autoConvertOffered = "com.ruswitcher.autoConvertOffered"
        static let lastWhatsNewVersion = "com.ruswitcher.lastWhatsNewVersion"
        static let lastBetaNotesShown = "com.ruswitcher.lastBetaNotesShown"
        static let keySound = "com.ruswitcher.keySound"
        static let layoutSoundsBySource = "com.antonjas.normalswitcher.layoutSoundsBySource"
        static let doubleAutoLayoutSound = "com.antonjas.normalswitcher.doubleAutoLayoutSound"
        static let migratedLayoutSounds = "com.antonjas.normalswitcher.migratedLayoutSounds"
        static let layoutSound = "com.antonjas.normalswitcher.layoutSound"
        static let caretTranslation = "com.ruswitcher.caretTranslation"
        static let caretTranslationTargets = "com.ruswitcher.caretTranslationTargets"
        static let caretTools = "com.ruswitcher.caretTools"
        static let caretPanelPosition = "com.ruswitcher.caretPanelPosition"
        static let caretLearnsCorrections = "com.ruswitcher.caretLearnsCorrections"
        static let caretFlag = "com.ruswitcher.caretFlag"
        static let secureInputNotice = "com.ruswitcher.secureInputNotice"
        static let hideMenuBarIcon = "com.ruswitcher.hideMenuBarIcon"
        static let frequencyPacks = "com.ruswitcher.frequencyPacks"
        static let frequencyPacksOffered = "com.ruswitcher.frequencyPacksOffered"
        static let frequencyPacksChecked = "com.ruswitcher.frequencyPacksChecked"
        static let monochromeIcon = "com.ruswitcher.monochromeIcon"
        static let deniedAppsAdded = "com.ruswitcher.deniedAppsAdded"
        static let deniedAppsRemoved = "com.ruswitcher.deniedAppsRemoved"
        static let deniedWords = "com.ruswitcher.deniedWords"
        static let alwaysConvertWords = "com.ruswitcher.alwaysConvertWords"
        // 3.5.0b: конвейер конца слова
        static let wordEndOnSpace = "com.ruswitcher.wordEnd.space"
        static let wordEndOnEnter = "com.ruswitcher.wordEnd.enter"
        static let wordEndOnTab = "com.ruswitcher.wordEnd.tab"
        static let fixTwoCaps = "com.ruswitcher.fixTwoCaps"
        static let typoStrength = "com.antonjas.normalswitcher.typoStrength"
        static let fixTypos = "com.ruswitcher.fixTypos"
        static let abbreviations = "com.ruswitcher.abbreviations"
    }

    private init() {
        importRuSwitcherInputPreferences()
    }

    private func importRuSwitcherInputPreferences() {
        let domain = "com.antonjas.normalswitcher"
        let marker = "\(domain).importedRuSwitcherInputPreferences"
        guard Bundle.main.bundleIdentifier == domain,
              !defaults.bool(forKey: marker) else { return }

        let existing = defaults.persistentDomain(forName: domain) ?? [:]
        let legacy = defaults.persistentDomain(forName: "com.ruswitcher.app") ?? [:]
        let groups = [
            [Keys.layout1ID, Keys.layout2ID],
            [Keys.triggerKey, Keys.triggerLeftOnly, Keys.triggerRightOnly, Keys.triggerDoubleTap],
        ]
        // Keep each layout pair or trigger configuration together.
        for keys in groups where keys.allSatisfy({ existing[$0] == nil }) {
            for key in keys {
                if let value = legacy[key] {
                    defaults.set(value, forKey: key)
                }
            }
        }
        defaults.set(true, forKey: marker)
    }

    // MARK: - Properties

    var clipboardHistoryEnabled: Bool {
        get { defaults.bool(forKey: Keys.clipboardHistoryEnabled) }
        set { defaults.set(newValue, forKey: Keys.clipboardHistoryEnabled) }
    }

    var clipboardImageLimit: Int {
        get {
            let saved = defaults.object(forKey: Keys.clipboardImageLimit) as? Int ?? ClipboardHistoryStore.defaultImageLimit
            return min(max(0, saved), ClipboardHistoryStore.maxImageLimit)
        }
        set { defaults.set(min(max(0, newValue), ClipboardHistoryStore.maxImageLimit), forKey: Keys.clipboardImageLimit) }
    }

    var clipboardHistoryPersistent: Bool {
        get { defaults.bool(forKey: Keys.clipboardHistoryPersistent) }
        set { defaults.set(newValue, forKey: Keys.clipboardHistoryPersistent) }
    }

    var clipboardHistoryShortcut: ClipboardHistoryShortcut {
        get {
            guard let data = defaults.data(forKey: Keys.clipboardHistoryShortcut),
                  let shortcut = try? JSONDecoder().decode(ClipboardHistoryShortcut.self, from: data) else {
                return .standard
            }
            return shortcut
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Keys.clipboardHistoryShortcut)
            }
        }
    }

    var autoSwitchEnabled: Bool {
        get { defaults.object(forKey: Keys.autoSwitch) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.autoSwitch) }
    }

    /// ID первой раскладки (пустая строка = авто-определение)
    var layout1ID: String {
        get { defaults.string(forKey: Keys.layout1ID) ?? "" }
        set { defaults.set(newValue, forKey: Keys.layout1ID) }
    }

    /// ID второй раскладки (пустая строка = авто-определение)
    var layout2ID: String {
        get { defaults.string(forKey: Keys.layout2ID) ?? "" }
        set { defaults.set(newValue, forKey: Keys.layout2ID) }
    }

    var debugLogEnabled: Bool {
        get { defaults.bool(forKey: Keys.debugLog) }
        set { defaults.set(newValue, forKey: Keys.debugLog) }
    }

    var skippedVersion: String {
        get { defaults.string(forKey: Keys.skippedVersion) ?? "" }
        set { defaults.set(newValue, forKey: Keys.skippedVersion) }
    }

    var lastUpdateCheck: Date? {
        get { defaults.object(forKey: Keys.lastUpdateCheck) as? Date }
        set { defaults.set(newValue, forKey: Keys.lastUpdateCheck) }
    }

    var launchAtLogin: Bool {
        get { defaults.object(forKey: Keys.launchAtLogin) as? Bool ?? false }
        set {
            defaults.set(newValue, forKey: Keys.launchAtLogin)
            let enabled = newValue
            DispatchQueue.main.async {
                self.doUpdateLoginItem(enabled: enabled)
            }
        }
    }

    /// Авто-проверка обновлений при запуске (дефолт: включено).
    /// На ручную проверку через меню не влияет.
    var checkUpdatesEnabled: Bool {
        get { defaults.object(forKey: Keys.checkUpdatesEnabled) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.checkUpdatesEnabled) }
    }

    /// Канал бета-версий: когда включён, авто-проверка обновлений также смотрит фид
    /// пред-релизов (version-beta.json) и предлагает более свежую бету. По умолчанию
    /// ВЫКЛ — обычные пользователи получают только стабильные релизы.
    var betaChannelEnabled: Bool {
        get { defaults.bool(forKey: Keys.betaChannelEnabled) }
        set { defaults.set(newValue, forKey: Keys.betaChannelEnabled) }
    }

    /// Язык интерфейса (пустая строка = авто-определение по системе)
    var interfaceLanguage: String {
        get { defaults.string(forKey: Keys.interfaceLanguage) ?? "" }
        set {
            defaults.set(newValue, forKey: Keys.interfaceLanguage)
            L10n.reloadLanguage()
        }
    }

    /// Системный запрос разрешений уже показывали: второй раз macOS его не покажет.
    var permissionsPrompted: Bool {
        get { defaults.bool(forKey: Keys.permissionsPrompted) }
        set { defaults.set(newValue, forKey: Keys.permissionsPrompted) }
    }

    var launchAtLoginAsked: Bool {
        get { defaults.bool(forKey: Keys.launchAtLoginAsked) }
        set { defaults.set(newValue, forKey: Keys.launchAtLoginAsked) }
    }

    var perAppLayout: Bool {
        get { defaults.bool(forKey: Keys.perAppLayout) }
        set { defaults.set(newValue, forKey: Keys.perAppLayout) }
    }

    // MARK: - Триггер конвертации

    /// Клавиша-триггер: "option" | "command" | "control" | "shift" | "capsLock".
    /// Дефолт — option (как было до 2.3, поведение не меняется).
    var triggerKey: String {
        get { defaults.string(forKey: Keys.triggerKey) ?? "option" }
        set { defaults.set(newValue, forKey: Keys.triggerKey) }
    }

    /// Реагировать только на правую клавишу модификатора (для option/command/control/shift).
    var triggerRightOnly: Bool {
        get { defaults.bool(forKey: Keys.triggerRightOnly) }
        set { defaults.set(newValue, forKey: Keys.triggerRightOnly) }
    }

    /// Двойной тап вместо одиночного.
    var triggerDoubleTap: Bool {
        get { defaults.bool(forKey: Keys.triggerDoubleTap) }
        set { defaults.set(newValue, forKey: Keys.triggerDoubleTap) }
    }

    /// issue #14: отдельный хоткей «просто переключить раскладку» (без конверсии) —
    /// в т.ч. модификаторные комбо (Ctrl+Shift), которые системно назначить нельзя.
    /// Кодировка как у triggerKey; пустая строка — выключен (дефолт).
    var switchHotkey: String {
        get { defaults.string(forKey: Keys.switchHotkey) ?? "" }
        set { defaults.set(newValue, forKey: Keys.switchHotkey) }
    }

    /// issue #14: смена раскладки по ДВОЙНОМУ тапу хоткея (зеркало triggerDoubleTap).
    var switchDoubleTap: Bool {
        get { defaults.bool(forKey: Keys.switchDoubleTap) }
        set { defaults.set(newValue, forKey: Keys.switchDoubleTap) }
    }

    /// issue #14: реагировать только на ПРАВУЮ клавишу хоткея (зеркало triggerRightOnly).
    /// Действует лишь для одиночных модификаторов; для комбо сторона не различается.
    var switchRightOnly: Bool {
        get { defaults.bool(forKey: Keys.switchRightOnly) }
        set { defaults.set(newValue, forKey: Keys.switchRightOnly) }
    }

    /// issue #29: хоткей смены регистра (кодировка как triggerKey; пустая строка — выключен, дефолт).
    var caseHotkey: String {
        get { defaults.string(forKey: Keys.caseHotkey) ?? "" }
        set { defaults.set(newValue, forKey: Keys.caseHotkey) }
    }
    var caseDoubleTap: Bool {
        get { defaults.bool(forKey: Keys.caseDoubleTap) }
        set { defaults.set(newValue, forKey: Keys.caseDoubleTap) }
    }
    var caseRightOnly: Bool {
        get { defaults.bool(forKey: Keys.caseRightOnly) }
        set { defaults.set(newValue, forKey: Keys.caseRightOnly) }
    }

    /// Все хоткеи одним способом (3.5). Триггер, смена раскладки и регистр живут в прежних
    /// ключах (обратная совместимость), новые — в com.ruswitcher.hotkey.<слот>.*.
    func hotkey(_ slot: HotkeySlot) -> HotkeySetting {
        func side(right: Bool, left: String) -> HotkeySide {
            right ? .right : (defaults.bool(forKey: left) ? .left : .any)
        }
        switch slot {
        case .trigger:
            return HotkeySetting(key: triggerKey, side: side(right: triggerRightOnly, left: Keys.triggerLeftOnly), doubleTap: triggerDoubleTap)
        case .switchLayout:
            return HotkeySetting(key: switchHotkey, side: side(right: switchRightOnly, left: Keys.switchLeftOnly), doubleTap: switchDoubleTap)
        case .changeCase:
            return HotkeySetting(key: caseHotkey, side: side(right: caseRightOnly, left: Keys.caseLeftOnly), doubleTap: caseDoubleTap)
        case .layout1, .layout2, .addException, .translate:
            let id = slot.rawValue
            return HotkeySetting(key: defaults.string(forKey: Keys.hotkeyKey(id)) ?? "",
                                 side: HotkeySide(rawValue: defaults.string(forKey: Keys.hotkeySide(id)) ?? "") ?? .any,
                                 doubleTap: defaults.bool(forKey: Keys.hotkeyDouble(id)))
        }
    }

    func setHotkey(_ slot: HotkeySlot, _ value: HotkeySetting) {
        switch slot {
        case .trigger:
            triggerKey = value.key.isEmpty ? "option" : value.key
            triggerRightOnly = value.side == .right
            defaults.set(value.side == .left, forKey: Keys.triggerLeftOnly)
            triggerDoubleTap = value.doubleTap
        case .switchLayout:
            switchHotkey = value.key
            switchRightOnly = value.side == .right
            defaults.set(value.side == .left, forKey: Keys.switchLeftOnly)
            switchDoubleTap = value.doubleTap
        case .changeCase:
            caseHotkey = value.key
            caseRightOnly = value.side == .right
            defaults.set(value.side == .left, forKey: Keys.caseLeftOnly)
            caseDoubleTap = value.doubleTap
        case .layout1, .layout2, .addException, .translate:
            let id = slot.rawValue
            defaults.set(value.key, forKey: Keys.hotkeyKey(id))
            defaults.set(value.side.rawValue, forKey: Keys.hotkeySide(id))
            defaults.set(value.doubleTap, forKey: Keys.hotkeyDouble(id))
        }
    }

    /// Caps Lock как триггер требует consume-tap (чтобы подавить переключение регистра).
    var triggerIsCapsLock: Bool { triggerKey == "capsLock" }

    /// Автоматическая конвертация «на лету» (детект неправильной раскладки на границе
    /// слова). Отдельный флаг от autoSwitchEnabled (тот гейтит РУЧНОЙ триггер).
    /// По умолчанию ВЫКЛ — точность важнее, не делаем ничего без явного включения.
    var autoConvert: Bool {
        get { defaults.bool(forKey: Keys.autoConvert) }
        set { defaults.set(newValue, forKey: Keys.autoConvert) }
    }

    /// issue #22 (вариант B): умная по-словная конверсия выделения — флипаем только слова не в
    /// той раскладке, а верный текст оставляем («iPhone стоит»). По умолчанию ВКЛ. Выключено —
    /// старое одностороннее поведение (всё выделение в одну сторону по текущей раскладке).
    var smartConversion: Bool {
        get { defaults.object(forKey: Keys.smartConversion) == nil ? true : defaults.bool(forKey: Keys.smartConversion) }
        set { defaults.set(newValue, forKey: Keys.smartConversion) }
    }

    /// issue #22 (вариант A): ручной триггер конвертирует ПО ТЕКСТУ — тотальный флип обеих
    /// письменностей (латиница↔кириллица) вместо направления по активной раскладке. Полезно
    /// для mixed-мусора, но переворачивает и намеренный второй язык. По умолчанию ВЫКЛ.
    /// Перебивает «Умную конверсию».
    var convertByText: Bool {
        get { defaults.bool(forKey: Keys.convertByText) }
        set { defaults.set(newValue, forKey: Keys.convertByText) }
    }

    /// issue #24: триггер конвертирует ВСЮ строку (от курсора до начала строки), а не только
    /// последнее слово — сам выделяет строку (без мыши) и прогоняет через умную конверсию.
    /// Удобно в терминале и когда набрал несколько слов не в той раскладке. По умолчанию ВЫКЛ.
    var convertWholeLine: Bool {
        get { defaults.bool(forKey: Keys.convertWholeLine) }
        set { defaults.set(newValue, forKey: Keys.convertWholeLine) }
    }

    /// issue #10: показывать флаг раскладки у текстовой каретки (бета). По умолчанию ВЫКЛ.
    /// issue #27: показывать неактивирующую подсказку, когда защищённый ввод ставит на паузу.
    /// По умолчанию включено; можно отключить тем, кому она мешает.
    var secureInputNoticeEnabled: Bool {
        get { defaults.object(forKey: Keys.secureInputNotice) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.secureInputNotice) }
    }

    /// Полностью скрыть иконку из меню-бара (запрос пользователя: «значок мозолит глаз»).
    /// По умолчанию ВЫКЛ. Путь назад — повторный запуск приложения: reopen-обработчик
    /// открывает Настройки (см. applicationShouldHandleReopen). Аварийный сброс:
    /// defaults delete com.ruswitcher.app com.ruswitcher.hideMenuBarIcon
    var hideMenuBarIcon: Bool {
        get { defaults.bool(forKey: Keys.hideMenuBarIcon) }
        set { defaults.set(newValue, forKey: Keys.hideMenuBarIcon) }
    }

    /// Скачиваемые частотные словари для автоконверсии (3.5). По умолчанию ВЫКЛ.
    var frequencyPacks: Bool {
        get { defaults.bool(forKey: Keys.frequencyPacks) }
        set { defaults.set(newValue, forKey: Keys.frequencyPacks) }
    }

    /// Разовое предложение скачать словари уже показывали (ответ «Позже» тоже считается).
    var frequencyPacksOffered: Bool {
        get { defaults.bool(forKey: Keys.frequencyPacksOffered) }
        set { defaults.set(newValue, forKey: Keys.frequencyPacksOffered) }
    }

    /// Когда последний раз сверяли паки с манифестом (обновления словарей).
    var frequencyPacksChecked: Date? {
        get { defaults.object(forKey: Keys.frequencyPacksChecked) as? Date }
        set { defaults.set(newValue, forKey: Keys.frequencyPacksChecked) }
    }

    var assistantBadge: Bool {
        get { defaults.bool(forKey: "assistant.caretBadge") }
        set { defaults.set(newValue, forKey: "assistant.caretBadge") }
    }

    var assistantCard: Bool {
        get { defaults.bool(forKey: "assistant.menuCard") }
        set { defaults.set(newValue, forKey: "assistant.menuCard") }
    }

    var lastAssistantCard: Date? {
        get { defaults.object(forKey: "assistant.lastMenuCard") as? Date }
        set { defaults.set(newValue, forKey: "assistant.lastMenuCard") }
    }

    var caretTools: Bool {
        get { defaults.bool(forKey: Keys.caretTools) }
        set { defaults.set(newValue, forKey: Keys.caretTools) }
    }

    var caretPanelTheme: CaretPanelTheme {
        get { defaults.string(forKey: "caret.panelTheme").flatMap(CaretPanelTheme.init(rawValue:)) ?? .system }
        set { defaults.set(newValue.rawValue, forKey: "caret.panelTheme") }
    }

    var caretPanelPosition: CaretPanelPosition {
        get { defaults.string(forKey: Keys.caretPanelPosition).flatMap(CaretPanelPosition.init(rawValue:)) ?? .automatic }
        set { defaults.set(newValue.rawValue, forKey: Keys.caretPanelPosition) }
    }

    var caretTranslationTargets: [String: String] {
        get { defaults.dictionary(forKey: Keys.caretTranslationTargets) as? [String: String] ?? [:] }
        set { defaults.set(newValue, forKey: Keys.caretTranslationTargets) }
    }

    var caretTranslation: Bool {
        get { defaults.bool(forKey: Keys.caretTranslation) }
        set { defaults.set(newValue, forKey: Keys.caretTranslation) }
    }

    var caretLearnsCorrections: Bool {
        get { defaults.object(forKey: Keys.caretLearnsCorrections) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.caretLearnsCorrections) }
    }

    var caretFlag: Bool {
        get { defaults.bool(forKey: Keys.caretFlag) }
        set { defaults.set(newValue, forKey: Keys.caretFlag) }
    }

    /// Режим работы через удалённый рабочий стол (Apple Screen Sharing и т.п.).
    /// При включении: tap поднимается на session-уровень (видит проброшенные
    /// нажатия), и инстанс «уступает удалёнке», если в фокусе клиент удалёнки.
    var remoteDesktopMode: Bool {
        get { defaults.bool(forKey: Keys.remoteDesktopMode) }
        set { defaults.set(newValue, forKey: Keys.remoteDesktopMode) }
    }

    /// Показывать ли тумблер «Режим удалённого стола» (видимая бета в 2.5). По умолчанию
    /// ВКЛючён; спрятать можно явно: `defaults write com.ruswitcher.app com.ruswitcher.showRemoteDesktopBeta -bool NO`.
    var showRemoteDesktopBeta: Bool {
        get {
            // Нет записи в defaults → считаем включённым (дефолт ON для 2.5).
            if defaults.object(forKey: Keys.showRemoteDesktopBeta) == nil { return true }
            return defaults.bool(forKey: Keys.showRemoteDesktopBeta)
        }
        set { defaults.set(newValue, forKey: Keys.showRemoteDesktopBeta) }
    }

    /// Последняя версия, для которой показали окно «Что нового». Пусто = ещё не показывали.
    var lastWhatsNewVersion: String {
        get { defaults.string(forKey: Keys.lastWhatsNewVersion) ?? "" }
        set { defaults.set(newValue, forKey: Keys.lastWhatsNewVersion) }
    }

    /// Последняя бета-версия, для которой показали окно «Что нового в бете» (отдельная
    /// витрина беты — текст берётся из notes бета-фида, не из локализованного whatsnew.body).
    var lastBetaNotesShown: String {
        get { defaults.string(forKey: Keys.lastBetaNotesShown) ?? "" }
        set { defaults.set(newValue, forKey: Keys.lastBetaNotesShown) }
    }

    /// Предлагали ли уже автозамену при первом запуске (онбординг показывается один раз).
    var autoConvertOffered: Bool {
        get { defaults.bool(forKey: Keys.autoConvertOffered) }
        set { defaults.set(newValue, forKey: Keys.autoConvertOffered) }
    }

    /// issue #7: звук при смене раскладки. По умолчанию OFF.
    var keySound: Bool {
        get { defaults.bool(forKey: Keys.keySound) }
        set { defaults.set(newValue, forKey: Keys.keySound) }
    }

    var doubleAutoLayoutSound: Bool {
        get { defaults.bool(forKey: Keys.doubleAutoLayoutSound) }
        set { defaults.set(newValue, forKey: Keys.doubleAutoLayoutSound) }
    }

    @MainActor
    func layoutSounds(including sourceID: String? = nil) -> [String: String] {
        let layouts = LayoutSwitcher.installedLayouts()
        var ids = layouts.map(LayoutSwitcher.sourceID).filter { !$0.isEmpty }
        if let sourceID, !sourceID.isEmpty, !ids.contains(sourceID) { ids.append(sourceID) }
        let saved = defaults.dictionary(forKey: Keys.layoutSoundsBySource) as? [String: String] ?? [:]
        guard !ids.isEmpty else { return saved }
        let migrated = defaults.bool(forKey: Keys.migratedLayoutSounds)
        let sounds = LayoutSound.assignments(
            saved, sources: ids, legacy: migrated ? nil : defaults.string(forKey: Keys.layoutSound),
            first: layout1ID.isEmpty ? LayoutSwitcher.autoDetectID1(from: layouts) : layout1ID,
            second: layout2ID.isEmpty ? LayoutSwitcher.autoDetectID2(from: layouts) : layout2ID
        )
        if sounds != saved { defaults.set(sounds, forKey: Keys.layoutSoundsBySource) }
        if !migrated { defaults.set(true, forKey: Keys.migratedLayoutSounds) }
        return sounds
    }

    @MainActor
    func setLayoutSound(_ sound: LayoutSound, for sourceID: String) {
        var sounds = layoutSounds(including: sourceID)
        sounds[sourceID] = sound.rawValue
        defaults.set(sounds, forKey: Keys.layoutSoundsBySource)
    }

    /// Иконка меню-бара в системном стиле: монохромная плашка «РУ/EN» (template)
    /// вместо цветного флага-эмодзи. По умолчанию OFF — флаг привычнее.
    var monochromeIcon: Bool {
        get { defaults.bool(forKey: Keys.monochromeIcon) }
        set { defaults.set(newValue, forKey: Keys.monochromeIcon) }
    }

    /// Приложения, где авто-конверсия выключена. Эффективный список = дефолты минус
    /// явно удалённые пользователем плюс явно добавленные. Так новые дефолты из будущих
    /// версий подхватываются автоматически, а правки пользователя сохраняются.
    var deniedApps: [String] {
        get {
            let removed = Set(defaults.stringArray(forKey: Keys.deniedAppsRemoved) ?? [])
            let added = defaults.stringArray(forKey: Keys.deniedAppsAdded) ?? []
            var result = AutoSwitchPolicy.defaultDeniedApps.filter { !removed.contains($0) }
            for a in added where !result.contains(a) { result.append(a) }
            return result
        }
        set {
            let defaultsSet = Set(AutoSwitchPolicy.defaultDeniedApps)
            let newSet = Set(newValue)
            let removed = AutoSwitchPolicy.defaultDeniedApps.filter { !newSet.contains($0) }
            let added = newValue.filter { !defaultsSet.contains($0) }
            defaults.set(removed, forKey: Keys.deniedAppsRemoved)
            defaults.set(added, forKey: Keys.deniedAppsAdded)
        }
    }

    /// Слова, которые авто-конверсия никогда не трогает.
    var deniedWords: [String] {
        get { defaults.stringArray(forKey: Keys.deniedWords) ?? [] }
        set { defaults.set(newValue, forKey: Keys.deniedWords) }
    }
    var deniedWordsSet: Set<String> { Set(deniedWords.map { $0.lowercased() }) }

    /// Слова, которые авто-конверсия переключает всегда (даже если их нет в словаре).
    var alwaysConvertWords: [String] {
        get { defaults.stringArray(forKey: Keys.alwaysConvertWords) ?? [] }
        set { defaults.set(newValue, forKey: Keys.alwaysConvertWords) }
    }
    var alwaysConvertWordsSet: Set<String> { Set(alwaysConvertWords.map { $0.lowercased() }) }

    // MARK: - 3.5.0b: конвейер конца слова

    /// На каких клавишах срабатывает конвейер (автоконверсия, автозамена, правка).
    /// Пробел — по умолчанию ВКЛ (как было), Enter/Tab — ВЫКЛ: Enter в мессенджере
    /// сразу отправляет сообщение вместе с исправленным словом.
    var wordEndOnSpace: Bool {
        get { defaults.object(forKey: Keys.wordEndOnSpace) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.wordEndOnSpace) }
    }
    var wordEndOnEnter: Bool {
        get { defaults.bool(forKey: Keys.wordEndOnEnter) }
        set { defaults.set(newValue, forKey: Keys.wordEndOnEnter) }
    }
    var wordEndOnTab: Bool {
        get { defaults.bool(forKey: Keys.wordEndOnTab) }
        set { defaults.set(newValue, forKey: Keys.wordEndOnTab) }
    }

    /// «КОгда» → «Когда». По умолчанию ВЫКЛ.
    var fixTwoCaps: Bool {
        get { defaults.bool(forKey: Keys.fixTwoCaps) }
        set { defaults.set(newValue, forKey: Keys.fixTwoCaps) }
    }

    /// Опечатка одной соседней клавишей и «1ю8» → «1.8». По умолчанию ВЫКЛ.
    var fixTypos: Bool {
        get { defaults.bool(forKey: Keys.fixTypos) }
        set { defaults.set(newValue, forKey: Keys.fixTypos) }
    }

    /// Existing preferences start at the most conservative level.
    var typoStrength: Int {
        get { min(3, max(1, defaults.integer(forKey: Keys.typoStrength))) }
        set { defaults.set(min(3, max(1, newValue)), forKey: Keys.typoStrength) }
    }

    /// Автозамена «сокращение → текст». Хранится массивом словарей; при записи чистится.
    var abbreviations: [Abbreviation] {
        get {
            let raw = defaults.array(forKey: Keys.abbreviations) as? [[String: String]] ?? []
            return raw.compactMap { d in
                guard let s = d["short"], let f = d["full"] else { return nil }
                return Abbreviation(short: s, full: f)
            }
        }
        set {
            defaults.set(Abbreviations.sanitize(newValue).map { ["short": $0.short, "full": $0.full] },
                         forKey: Keys.abbreviations)
        }
    }

    /// Конвейер нужен, если включено хоть что-то из его шагов.
    var wordEndPipelineActive: Bool {
        autoConvert || fixTwoCaps || fixTypos || !abbreviations.isEmpty
    }

    // MARK: - GitHub coordinates (единственный источник — чтобы при переименовании
    // репозитория правка была в одном месте)
    static let githubOwner = "Thalassiochthon"
    static let githubRepo = "NormalSwitcher"
    static var githubURL: String { "https://github.com/\(githubOwner)/\(githubRepo)" }
    static var releasesURL: URL? { URL(string: "\(githubURL)/releases") }

    /// Team ID (Apple Developer), которым подписаны релизы. Используется для
    /// пиннинга подписи при авто-обновлении.
    static let developerTeamID = "HDFDUW2PQ7"
    static func releaseDMGURL(version: String) -> String {
        "\(githubURL)/releases/download/v\(version)/\(githubRepo)-\(version).dmg"
    }

    // MARK: - Login Item

    private func doUpdateLoginItem(enabled: Bool) {
        let service = SMAppService.mainApp
        do {
            if enabled {
                try service.register()
                rslog("Login item registered")
            } else {
                try service.unregister()
                rslog("Login item unregistered")
            }
        } catch {
            rslog("Login item error: \(error)")
        }
    }

    /// Текущий статус автозапуска (может отличаться от настройки)
    var loginItemStatus: SMAppService.Status {
        SMAppService.mainApp.status
    }
}
