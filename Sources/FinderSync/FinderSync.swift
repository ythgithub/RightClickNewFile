import Cocoa
import FinderSync
import os

private let logger = Logger(subsystem: ConfigStore.extensionBundleIdentifier, category: "FinderSync")

private enum MenuAction {
    case builtIn(FileTemplateItem)
    case custom(URL)
}

@objc(FinderSync)
public final class FinderSync: FIFinderSync {
    private let menuLock = NSLock()
    private var menuActions: [Int: MenuAction] = [:]
    private var tagsByMenuKind: [UInt: [Int]] = [:]
    private var nextMenuTag = 1000
    public override init() {
        super.init()
        ConfigStore.ensureDirectoriesExist()
        refreshMonitoredDirectories()

        let wsCenter = NSWorkspace.shared.notificationCenter
        wsCenter.addObserver(
            self,
            selector: #selector(handleVolumeChange(_:)),
            name: NSWorkspace.didMountNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleVolumeChange(_:)),
            name: NSWorkspace.didUnmountNotification,
            object: nil
        )
        logger.info("FinderSync initialized")
    }

    deinit {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    @objc private func handleVolumeChange(_ notification: Notification) {
        refreshMonitoredDirectories()
    }

    private func refreshMonitoredDirectories() {
        var urls = Set<URL>()
        urls.insert(URL(fileURLWithPath: "/"))
        urls.insert(ConfigStore.realHomeDirectoryURL())
        if let mounted = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: nil,
            options: [.skipHiddenVolumes]
        ) {
            for volumeURL in mounted {
                urls.insert(volumeURL)
            }
        }
        FIFinderSyncController.default().directoryURLs = urls
        let paths = urls.map(\.path).sorted().joined(separator: ", ")
        logger.info("Monitoring directories: \(paths, privacy: .public)")
    }

    public override func beginObservingDirectory(at url: URL) {
        logger.debug("beginObservingDirectory: \(url.path, privacy: .public)")
    }

    public override func menu(for menuKind: FIMenuKind) -> NSMenu {
        logger.debug("menu requested for kind=\(menuKind.rawValue, privacy: .public)")
        let menu = NSMenu(title: "")
        switch menuKind {
        case .contextualMenuForContainer, .contextualMenuForItems, .toolbarItemMenu:
            break
        case .contextualMenuForSidebar:
            return menu
        @unknown default:
            return menu
        }

        let settings = ConfigStore.loadSettings()
        let officeItems = settings.items.filter { $0.isEnabled && $0.category == .office }
        let devItems = settings.items.filter { $0.isEnabled && $0.category == .dev }
        let customTemplates = ConfigStore.listCustomTemplates()

        if officeItems.isEmpty && devItems.isEmpty && customTemplates.isEmpty {
            resetMenuActions(for: menuKind)
            return menu
        }

        resetMenuActions(for: menuKind)

        let rootItem = NSMenuItem(title: "新建文件", action: nil, keyEquivalent: "")
        if let rootIcon = NSImage(systemSymbolName: "doc.badge.plus", accessibilityDescription: "新建文件") {
            rootIcon.isTemplate = true
            rootIcon.size = NSSize(width: 16, height: 16)
            rootItem.image = rootIcon
        }

        let submenu = NSMenu(title: "新建文件")

        for item in officeItems {
            submenu.addItem(makeBuiltInMenuItem(item, menuKind: menuKind))
        }

        if !officeItems.isEmpty && !devItems.isEmpty {
            submenu.addItem(NSMenuItem.separator())
        }

        for item in devItems {
            submenu.addItem(makeBuiltInMenuItem(item, menuKind: menuKind))
        }

        if !customTemplates.isEmpty {
            if !officeItems.isEmpty || !devItems.isEmpty {
                submenu.addItem(NSMenuItem.separator())
            }
            for templateURL in customTemplates {
                submenu.addItem(makeCustomMenuItem(templateURL, menuKind: menuKind))
            }
        }

        rootItem.submenu = submenu
        menu.addItem(rootItem)
        return menu
    }

    private func resetMenuActions(for kind: FIMenuKind) {
        menuLock.lock()
        defer { menuLock.unlock() }
        if let oldTags = tagsByMenuKind.removeValue(forKey: kind.rawValue) {
            for tag in oldTags {
                menuActions.removeValue(forKey: tag)
            }
        }
    }

    private func registerMenuAction(_ action: MenuAction, for kind: FIMenuKind) -> Int {
        menuLock.lock()
        defer { menuLock.unlock() }
        let tag = nextMenuTag
        nextMenuTag = nextMenuTag >= Int.max - 1 ? 1000 : nextMenuTag + 1
        menuActions[tag] = action
        tagsByMenuKind[kind.rawValue, default: []].append(tag)
        return tag
    }

    private func makeBuiltInMenuItem(_ item: FileTemplateItem, menuKind: FIMenuKind) -> NSMenuItem {
        let menuItem = NSMenuItem(title: item.title, action: #selector(handleCreateFile(_:)), keyEquivalent: "")
        menuItem.target = self
        menuItem.tag = registerMenuAction(.builtIn(item), for: menuKind)
        if let symbol = NSImage(systemSymbolName: item.sfSymbol, accessibilityDescription: item.title) {
            symbol.isTemplate = true
            symbol.size = NSSize(width: 16, height: 16)
            menuItem.image = symbol
        }
        return menuItem
    }

    private func makeCustomMenuItem(_ templateURL: URL, menuKind: FIMenuKind) -> NSMenuItem {
        let title = templateURL.lastPathComponent
        let menuItem = NSMenuItem(title: title, action: #selector(handleCreateFile(_:)), keyEquivalent: "")
        menuItem.target = self
        menuItem.tag = registerMenuAction(.custom(templateURL), for: menuKind)
        let icon = NSWorkspace.shared.icon(forFile: templateURL.path)
        icon.size = NSSize(width: 16, height: 16)
        menuItem.image = icon
        return menuItem
    }

    @objc private func handleCreateFile(_ sender: NSMenuItem) {
        menuLock.lock()
        let action = menuActions[sender.tag]
        menuLock.unlock()

        guard let action else {
            logger.error("No menu action found for tag=\(sender.tag, privacy: .public), title=\(sender.title, privacy: .public)")
            showErrorAlert(message: "无法识别所选的新建文件项，请重试。")
            return
        }

        let controller = FIFinderSyncController.default()
        let targetDirectory: URL?
        if let targeted = controller.targetedURL() {
            targetDirectory = targeted
        } else if let firstSelected = controller.selectedItemURLs()?.first {
            targetDirectory = firstSelected.deletingLastPathComponent()
        } else {
            targetDirectory = nil
        }

        guard let directory = targetDirectory else {
            logger.error("Unable to determine target directory")
            showErrorAlert(message: "无法确定当前目标文件夹。")
            return
        }

        let settings = ConfigStore.loadSettings()
        let extensionBundle = Bundle(for: FinderSync.self)

        do {
            let createdURL: URL
            switch action {
            case .builtIn(let item):
                createdURL = try ConfigStore.createBuiltInFile(item, in: directory, bundle: extensionBundle)
            case .custom(let templateURL):
                createdURL = try ConfigStore.createFromCustomTemplate(templateURL, in: directory)
            }

            DispatchQueue.main.async {
                NSWorkspace.shared.activateFileViewerSelecting([createdURL])
                if settings.openAfterCreate {
                    NSWorkspace.shared.open(createdURL)
                }
            }
        } catch {
            logger.error("Failed to create file in \(directory.path, privacy: .public): \(error.localizedDescription, privacy: .public)")
            showErrorAlert(message: error.localizedDescription)
        }
    }

    private func showErrorAlert(message: String) {
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "无法在此目录新建文件"
            alert.informativeText = message
            alert.addButton(withTitle: "好")
            alert.window.level = .floating
            alert.runModal()
        }
    }
}
