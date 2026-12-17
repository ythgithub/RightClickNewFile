import Cocoa
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

enum ExtensionState: Equatable {
    case enabled
    case disabled
    case notRegistered
    case error(String)

    var title: String {
        switch self {
        case .enabled:
            return "已启用"
        case .disabled:
            return "未启用（已在系统注册）"
        case .notRegistered:
            return "未注册"
        case .error(let message):
            return "检查失败：\(message)"
        }
    }

    var color: Color {
        switch self {
        case .enabled:
            return .green
        case .disabled:
            return .orange
        case .notRegistered, .error:
            return .red
        }
    }
}

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var settings: AppSettings
    @Published var customTemplates: [URL] = []
    @Published var extensionState: ExtensionState = .notRegistered
    @Published var statusDetail: String = ""

    init() {
        ConfigStore.ensureDirectoriesExist()
        self.settings = ConfigStore.loadSettings()
        refreshCustomTemplates()
        refreshExtensionStatus()
    }

    func updateItemEnabled(_ id: String, isEnabled: Bool) {
        guard let index = settings.items.firstIndex(where: { $0.id == id }) else { return }
        settings.items[index].isEnabled = isEnabled
        ConfigStore.saveSettings(settings)
    }

    func setOpenAfterCreate(_ openAfterCreate: Bool) {
        settings.openAfterCreate = openAfterCreate
        ConfigStore.saveSettings(settings)
    }

    func refreshCustomTemplates() {
        customTemplates = ConfigStore.listCustomTemplates()
    }

    func openCustomTemplatesFolder() {
        ConfigStore.ensureDirectoriesExist()
        NSWorkspace.shared.open(ConfigStore.customTemplatesDirectory)
    }

    func refreshExtensionStatus() {
        let result = runPluginkit(["-m", "-v", "-i", ConfigStore.extensionBundleIdentifier])
        guard result.exitCode == 0 else {
            extensionState = .error(result.output.isEmpty ? "pluginkit 错误" : result.output)
            statusDetail = result.output
            return
        }

        let lines = result.output
            .split(separator: "\n")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { $0.contains(ConfigStore.extensionBundleIdentifier) }

        guard let line = lines.first else {
            extensionState = .notRegistered
            statusDetail = "尚未向系统注册 Finder 扩展"
            return
        }

        statusDetail = line
        if line.hasPrefix("+") {
            extensionState = .enabled
        } else if line.hasPrefix("-") {
            extensionState = .disabled
        } else {
            extensionState = .disabled
        }
    }

    func enableExtension() {
        if let appexURL = embeddedAppexURL() {
            _ = runPluginkit(["-a", appexURL.path])
        }
        let enableResult = runPluginkit(["-e", "use", "-i", ConfigStore.extensionBundleIdentifier])
        if enableResult.exitCode != 0 && !enableResult.output.isEmpty {
            statusDetail = enableResult.output
        }
        refreshExtensionStatus()
    }

    func openSystemExtensionSettings() {
        let urls = [
            "x-apple.systempreferences:com.apple.ExtensionsPreferences",
            "x-apple.systempreferences:com.apple.LoginItems-Settings.extension"
        ]
        for raw in urls {
            if let url = URL(string: raw), NSWorkspace.shared.open(url) {
                return
            }
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
    }

    private func embeddedAppexURL() -> URL? {
        if let url = Bundle.main.builtInPlugInsURL?.appendingPathComponent("RightClickNewFileFinderSync.appex"),
           FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        let fallback = URL(fileURLWithPath: "/Applications/RightClickNewFile.app/Contents/PlugIns/RightClickNewFileFinderSync.appex")
        return FileManager.default.fileExists(atPath: fallback.path) ? fallback : nil
    }

    private func runPluginkit(_ arguments: [String]) -> (exitCode: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pluginkit")
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return (process.terminationStatus, output)
        } catch {
            return (-1, error.localizedDescription)
        }
    }
}

struct SettingsView: View {
    @StateObject private var viewModel = SettingsViewModel()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                extensionCard
                builtInTypesCard
                customTemplatesCard
                behaviorCard
            }
            .padding(20)
        }
        .frame(minWidth: 520, idealWidth: 540, minHeight: 580, idealHeight: 620)
    }

    private var extensionCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(viewModel.extensionState.color)
                        .frame(width: 10, height: 10)
                    Text("访达扩展状态：\(viewModel.extensionState.title)")
                        .font(.headline)
                    Spacer()
                    Button("刷新状态") {
                        viewModel.refreshExtensionStatus()
                    }
                }

                if !viewModel.statusDetail.isEmpty {
                    Text(viewModel.statusDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }

                HStack(spacing: 10) {
                    Button("一键启用扩展") {
                        viewModel.enableExtension()
                    }
                    .buttonStyle(.borderedProminent)

                    Button("打开系统扩展设置") {
                        viewModel.openSystemExtensionSettings()
                    }
                }

                Text("提示：如果右键菜单暂未出现，可在「系统设置 → 通用 → 登录项与扩展 → 访达扩展」中勾选启用，或按 Option + 右键重启访达。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(6)
        } label: {
            Label("Finder 右键扩展", systemImage: "puzzlepiece.extension")
        }
    }

    private var builtInTypesCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                templateGroup(title: "常用办公文档", category: .office)
                Divider()
                templateGroup(title: "开发与配置文件", category: .dev)
            }
            .padding(6)
        } label: {
            Label("内置文件类型", systemImage: "doc.badge.plus")
        }
    }

    private func templateGroup(title: String, category: TemplateCategory) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            let items = viewModel.settings.items.filter { $0.category == category }
            ForEach(items) { item in
                Toggle(isOn: Binding(
                    get: { item.isEnabled },
                    set: { viewModel.updateItemEnabled(item.id, isEnabled: $0) }
                )) {
                    HStack {
                        Image(systemName: item.sfSymbol)
                            .frame(width: 18)
                            .foregroundStyle(.secondary)
                        Text(item.title)
                        Spacer()
                        Text("\(item.defaultBaseName).\(item.fileExtension)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var customTemplatesCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Text("将任意文件放入下方模板目录，右键「新建文件」子菜单会自动显示对应条目：")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(ConfigStore.customTemplatesDirectory.path)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)

                HStack(spacing: 10) {
                    Button("打开模板文件夹") {
                        viewModel.openCustomTemplatesFolder()
                    }
                    Button("刷新") {
                        viewModel.refreshCustomTemplates()
                    }
                }

                if viewModel.customTemplates.isEmpty {
                    Text("当前暂无自定义模板文件")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(viewModel.customTemplates, id: \.path) { url in
                            HStack(spacing: 6) {
                                Image(systemName: "doc")
                                    .foregroundStyle(.secondary)
                                Text(url.lastPathComponent)
                                    .font(.callout)
                            }
                        }
                    }
                    .padding(.top, 2)
                }
            }
            .padding(6)
        } label: {
            Label("自定义模板文件夹", systemImage: "folder.badge.plus")
        }
    }

    private var behaviorCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                Toggle("新建文件后自动用默认应用打开", isOn: Binding(
                    get: { viewModel.settings.openAfterCreate },
                    set: { viewModel.setOpenAfterCreate($0) }
                ))
                Text("关闭时仅在访达中自动选中文件，按回车即可重命名。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(6)
        } label: {
            Label("新建后行为", systemImage: "gearshape")
        }
    }
}

@main
struct RightClickNewFileApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("右键新建文件") {
            SettingsView()
        }
        .windowResizability(.contentSize)
    }
}
