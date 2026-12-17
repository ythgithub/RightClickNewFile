import Darwin
import Foundation

public enum TemplateCategory: String, Codable, CaseIterable {
    case office
    case dev
}

public struct FileTemplateItem: Codable, Identifiable, Equatable {
    public let id: String
    public var title: String
    public var defaultBaseName: String
    public var fileExtension: String
    public var category: TemplateCategory
    public var bundledTemplateName: String?
    public var defaultTextContent: String
    public var isEnabled: Bool
    public var sfSymbol: String

    public init(
        id: String,
        title: String,
        defaultBaseName: String,
        fileExtension: String,
        category: TemplateCategory,
        bundledTemplateName: String?,
        defaultTextContent: String,
        isEnabled: Bool,
        sfSymbol: String
    ) {
        self.id = id
        self.title = title
        self.defaultBaseName = defaultBaseName
        self.fileExtension = fileExtension
        self.category = category
        self.bundledTemplateName = bundledTemplateName
        self.defaultTextContent = defaultTextContent
        self.isEnabled = isEnabled
        self.sfSymbol = sfSymbol
    }
}

public struct AppSettings: Codable, Equatable {
    public var items: [FileTemplateItem]
    public var openAfterCreate: Bool

    public init(items: [FileTemplateItem], openAfterCreate: Bool = false) {
        self.items = items
        self.openAfterCreate = openAfterCreate
    }
}

public enum ConfigStore {
    public static let hostBundleIdentifier = "io.github.ythgithub.RightClickNewFile"
    public static let extensionBundleIdentifier = "io.github.ythgithub.RightClickNewFile.FinderSync"

    public static func realHomeDirectoryURL() -> URL {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir), isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    public static var appSupportDirectory: URL {
        realHomeDirectoryURL()
            .appendingPathComponent("Library/Application Support/RightClickNewFile", isDirectory: true)
    }

    public static var configFileURL: URL {
        appSupportDirectory.appendingPathComponent("config.json", isDirectory: false)
    }

    public static var customTemplatesDirectory: URL {
        appSupportDirectory.appendingPathComponent("Templates", isDirectory: true)
    }

    public static func ensureDirectoriesExist() {
        let fm = FileManager.default
        try? fm.createDirectory(at: appSupportDirectory, withIntermediateDirectories: true)
        try? fm.createDirectory(at: customTemplatesDirectory, withIntermediateDirectories: true)
    }

    public static func defaultItems() -> [FileTemplateItem] {
        [
            FileTemplateItem(
                id: "txt",
                title: "纯文本文档 (.txt)",
                defaultBaseName: "新建文本文档",
                fileExtension: "txt",
                category: .office,
                bundledTemplateName: nil,
                defaultTextContent: "",
                isEnabled: true,
                sfSymbol: "doc.text"
            ),
            FileTemplateItem(
                id: "docx",
                title: "Word 文档 (.docx)",
                defaultBaseName: "新建 Word 文档",
                fileExtension: "docx",
                category: .office,
                bundledTemplateName: "blank.docx",
                defaultTextContent: "",
                isEnabled: true,
                sfSymbol: "doc.richtext"
            ),
            FileTemplateItem(
                id: "xlsx",
                title: "Excel 表格 (.xlsx)",
                defaultBaseName: "新建 Excel 表格",
                fileExtension: "xlsx",
                category: .office,
                bundledTemplateName: "blank.xlsx",
                defaultTextContent: "",
                isEnabled: true,
                sfSymbol: "tablecells"
            ),
            FileTemplateItem(
                id: "pptx",
                title: "PPT 演示文稿 (.pptx)",
                defaultBaseName: "新建 PPT 演示文稿",
                fileExtension: "pptx",
                category: .office,
                bundledTemplateName: "blank.pptx",
                defaultTextContent: "",
                isEnabled: true,
                sfSymbol: "play.rectangle"
            ),
            FileTemplateItem(
                id: "json",
                title: "JSON 文件 (.json)",
                defaultBaseName: "新建配置",
                fileExtension: "json",
                category: .dev,
                bundledTemplateName: nil,
                defaultTextContent: "{}\n",
                isEnabled: true,
                sfSymbol: "curlybraces"
            ),
            FileTemplateItem(
                id: "yaml",
                title: "YAML 文件 (.yaml)",
                defaultBaseName: "新建配置",
                fileExtension: "yaml",
                category: .dev,
                bundledTemplateName: nil,
                defaultTextContent: "# YAML\n",
                isEnabled: true,
                sfSymbol: "list.bullet.indent"
            ),
            FileTemplateItem(
                id: "py",
                title: "Python 脚本 (.py)",
                defaultBaseName: "script",
                fileExtension: "py",
                category: .dev,
                bundledTemplateName: nil,
                defaultTextContent: "#!/usr/bin/env python3\n",
                isEnabled: true,
                sfSymbol: "chevron.left.forwardslash.chevron.right"
            ),
            FileTemplateItem(
                id: "sh",
                title: "Shell 脚本 (.sh)",
                defaultBaseName: "script",
                fileExtension: "sh",
                category: .dev,
                bundledTemplateName: nil,
                defaultTextContent: "#!/usr/bin/env bash\n",
                isEnabled: true,
                sfSymbol: "terminal"
            )
        ]
    }

    public static func loadSettings() -> AppSettings {
        ensureDirectoriesExist()
        let defaults = defaultItems()
        guard let data = try? Data(contentsOf: configFileURL),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings(items: defaults, openAfterCreate: false)
        }

        let existingIDs = Set(decoded.items.map(\.id))
        let missing = defaults.filter { !existingIDs.contains($0.id) }
        return AppSettings(items: decoded.items + missing, openAfterCreate: decoded.openAfterCreate)
    }

    public static func saveSettings(_ settings: AppSettings) {
        ensureDirectoriesExist()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(settings) else { return }
        try? data.write(to: configFileURL, options: .atomic)
    }

    public static func listCustomTemplates() -> [URL] {
        ensureDirectoriesExist()
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(
            at: customTemplatesDirectory,
            includingPropertiesForKeys: [.isRegularFileKey, .isHiddenKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return urls.filter { url in
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isHiddenKey])
            return (values?.isRegularFile ?? false) && !(values?.isHidden ?? false)
        }
        .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    public static func uniqueTargetURL(in directory: URL, baseName: String, ext: String) -> URL {
        let fm = FileManager.default
        let cleanBase = baseName.isEmpty ? "新建文件" : baseName
        let cleanExt = ext.trimmingCharacters(in: CharacterSet(charactersIn: "."))

        func candidateURL(index: Int?) -> URL {
            let suffix = index.map { " \($0)" } ?? ""
            let fileName = cleanExt.isEmpty ? "\(cleanBase)\(suffix)" : "\(cleanBase)\(suffix).\(cleanExt)"
            return directory.appendingPathComponent(fileName, isDirectory: false)
        }

        let first = candidateURL(index: nil)
        if !fm.fileExists(atPath: first.path) {
            return first
        }

        var counter = 2
        while true {
            let candidate = candidateURL(index: counter)
            if !fm.fileExists(atPath: candidate.path) {
                return candidate
            }
            counter += 1
        }
    }

    public static func createBuiltInFile(_ item: FileTemplateItem, in directory: URL, bundle: Bundle) throws -> URL {
        let targetURL = uniqueTargetURL(in: directory, baseName: item.defaultBaseName, ext: item.fileExtension)

        if let templateName = item.bundledTemplateName,
           let templateURL = bundledTemplateURL(named: templateName, in: bundle) {
            try FileManager.default.copyItem(at: templateURL, to: targetURL)
            return targetURL
        }

        guard let data = item.defaultTextContent.data(using: .utf8) else {
            throw CocoaError(.fileWriteInapplicableStringEncoding)
        }
        try data.write(to: targetURL, options: .withoutOverwriting)
        return targetURL
    }

    public static func createFromCustomTemplate(_ templateURL: URL, in directory: URL) throws -> URL {
        let ext = templateURL.pathExtension
        let base = templateURL.deletingPathExtension().lastPathComponent
        let targetURL = uniqueTargetURL(in: directory, baseName: base, ext: ext)
        try FileManager.default.copyItem(at: templateURL, to: targetURL)
        return targetURL
    }

    private static func bundledTemplateURL(named fileName: String, in bundle: Bundle) -> URL? {
        let url = URL(fileURLWithPath: fileName)
        let ext = url.pathExtension
        let name = url.deletingPathExtension().lastPathComponent
        if let direct = bundle.url(forResource: name, withExtension: ext, subdirectory: "Templates") {
            return direct
        }
        return bundle.url(forResource: name, withExtension: ext)
    }
}
