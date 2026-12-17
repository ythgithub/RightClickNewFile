# RightClickNewFile（右键新建文件）

一款轻量级 macOS 原生访达（Finder）右键扩展工具，让你像使用 Windows 一样，在访达空白处或文件上点击右键即可直接新建 Word、Excel、PPT、TXT、脚本、配置文件或任意自定义模板文件。

![macOS](https://img.shields.io/badge/macOS-14.0%2B-blue)
![Architecture](https://img.shields.io/badge/Arch-Universal%20(Apple%20Silicon%20%2B%20Intel)-brightgreen)
![License](https://img.shields.io/badge/License-MIT-green)

<!-- 建议后续补充真实截图：
![RightClickNewFile Context Menu](docs/screenshot-menu.png)
![RightClickNewFile Settings](docs/screenshot-settings.png)
-->

## 功能特性

- **常用办公文档**：纯文本（`.txt`）、Word（`.docx`）、Excel（`.xlsx`）、PPT（`.pptx`），内置符合 OOXML 规范的最小合法空白模板，可用 WPS 或 Microsoft Office 直接打开。
- **常用开发与配置文件**：JSON（`.json`）、YAML（`.yaml`）、Python（`.py`）、Shell（`.sh`）。
- **自定义模板文件夹**：将任意文件放入 `~/Library/Application Support/RightClickNewFile/Templates/`，右键菜单会自动读取并展示（附带文件图标）。
- **Windows 式交互体验**：
  - 点击即按默认文件名生成，重名时自动递增编号（如 `新建文本文档.txt` → `新建文本文档 2.txt`）。
  - 生成后自动在访达中高亮选中，按 `Enter` 即可直接重命名（可选配置为新建后自动用默认应用打开）。
  - 自动监听根目录、用户主目录及所有外接挂载磁盘卷（支持外接硬盘热插拔）。
  - 遇到只读磁盘或无权限目录时，弹窗提示具体原因。
- **轻量设置宿主应用**：平时不常驻菜单栏和 Dock，关闭设置窗口即退出；右键菜单由系统托管，关闭主程序后依然照常工作。

## 系统要求

- **macOS 14.0** 及以上版本
- 支持 **Apple Silicon (arm64)** 与 **Intel (x86_64)**（默认构建 Universal Binary）
- 从源码编译需要安装 Xcode 或 Command Line Tools（`xcode-select --install`）

## 安装方法

### 方式一：从源码编译安装（推荐）

```bash
git clone https://github.com/ythgithub/RightClickNewFile.git
cd RightClickNewFile
bash scripts/build_and_install.sh
```

可选参数：
- 仅编译不安装：`bash scripts/build_and_install.sh --build-only`
- 仅编译当前芯片架构：`bash scripts/build_and_install.sh --arch native`

### 方式二：从 GitHub Releases 下载

1. 从 [Releases](https://github.com/ythgithub/RightClickNewFile/releases) 下载压缩包并解压，将 `RightClickNewFile.app` 拖入 `/Applications/`（应用程序）。
2. 由于本开源项目目前使用本地 ad-hoc 签名（无付费 Apple Developer ID 证书与公证），首次运行前可能会被 macOS Gatekeeper 拦截，可任选以下方式放行：
   - 终端执行：`xattr -cr /Applications/RightClickNewFile.app`
   - 或在「系统设置 → 隐私与安全性」中点击「仍要打开」。
3. 打开一次 `/Applications/RightClickNewFile.app`，点击「一键启用扩展」。

## 启用与刷新访达扩展

安装完成后如果访达右键尚未立即出现「新建文件」子菜单：

1. 打开「系统设置 → 通用 → 登录项与扩展 → 访达扩展」（或打开 **RightClickNewFile.app** 点击「打开系统扩展设置」），确认已勾选开启。
2. 重启访达使扩展生效：按住 `Option` 键右键点击程序坞中的「访达」图标选择「重新开启」，或在终端执行：
   ```bash
   killall Finder
   ```

## 自定义模板

1. 打开 `/Applications/RightClickNewFile.app`，点击「打开模板文件夹」。
2. 或直接将模板文件放入：
   ```text
   ~/Library/Application Support/RightClickNewFile/Templates/
   ```
3. 右键菜单会在分隔线下方实时加载该目录中的所有模板，无需重启访达。

## 常见问题与已知限制

- **为什么不能上架 Mac App Store？**
  为了像桌面工具一样免去每个文件夹逐个授权弹窗，扩展使用了 `com.apple.security.temporary-exception.files.absolute-path.read-write`（`/`），该权限仅适用于开源/本地分发，不符合 Mac App Store 沙盒审核策略。
- **只读磁盘或无权限目录**：例如未安装写入驱动的 NTFS 外接硬盘、只读 `.dmg` 镜像或系统保护目录，新建时会弹出权限错误提示。
- **特殊位置提示**：目前版本在普通本地目录、用户目录及外接读写磁盘中工作正常；**桌面背景空白处**、iCloud Drive / OneDrive 等第三方云盘（File Provider）目录尚未完整覆盖实测。

## 卸载方法

```bash
bash scripts/uninstall.sh
```

如需同时删除本地配置和自定义模板目录：

```bash
bash scripts/uninstall.sh --purge
```

## 开源协议

基于 [MIT License](LICENSE) 开源。
