<p align="center">
  <img src="Resources/AppIcon.png" width="128" height="128" alt="Dock 窗口悬浮预览图标">
</p>

<h1 align="center">Dock 窗口悬浮预览</h1>

<p align="center">
  把鼠标停在 macOS Dock 的应用图标上，快速预览并切换该应用的所有窗口。
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-111111?logo=apple">
  <img alt="Swift 5.10" src="https://img.shields.io/badge/Swift-5.10-F05138?logo=swift&logoColor=white">
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/License-MIT-2ea44f"></a>
</p>

## 功能

- 悬停 Dock 应用图标即可选择窗口。卡片先显示标题，随后按需补上缩略图。
- 30 秒内再次悬停同一应用，立即显示上次的窗口列表，包括空列表。停留满 2 秒后刷新一次，提前移开会取消刷新。
- 最小化的窗口带有减号图标。点击卡片或用键盘选中即可恢复该窗口。
- 默认高亮最近识别的主窗口。使用 `Ctrl+Tab` 时，刷新会保留仍然存在的高亮窗口。
- 点击缩略图切换到对应窗口；点击其他窗口后，已有缩略图的位置不会互换。
- 支持 `Ctrl+Tab` 按顺序循环选择窗口，`Ctrl+Shift+Tab` 反向选择，松开 `Ctrl` 即激活高亮窗口。
- 超过两行后可滚动查看，键盘选择会自动滚动到高亮卡片。
- 在预览面板中直接正常退出当前应用。
- 支持底部、左侧和右侧 Dock。更换显示器或移动 Dock 后会更新预览位置。
- 使用鼠标事件、轻量元数据校验和缩略图缓存减少系统开销。

## 使用方式

1. 将鼠标停在 Dock 中正在运行的应用图标上。
2. 预览面板弹出后，高亮边框表示当前选择，默认是最近识别的主窗口。
3. 可以直接点击卡片切换，也可以按住 `Ctrl` 并重复按 `Tab` 循环高亮；同时按住 `Shift` 可反向循环。
4. 松开 `Ctrl` 后，应用会激活当前高亮的窗口并收起预览面板。循环选择时可按 `Esc` 取消。
5. 点击面板右上角的红色电源按钮，可正常退出该应用。

## 系统要求

- macOS 14 Sonoma 或更高版本
- 辅助功能权限：识别 Dock 图标并激活目标窗口
- 屏幕与系统音频录制权限：生成窗口缩略图

## 下载

前往 [Releases](https://github.com/zanglikun/mac-dock-window-preview/releases/latest) 下载最新的 `DockWindowPreview-*-macos.zip`，解压后将“窗口悬浮预览.app”移入“应用程序”即可。

当前 Release 使用本地签名，尚未经过 Apple 公证。如果 macOS 首次打开时提示无法验证开发者，请在 Finder 中右键点击应用，选择“打开”并再次确认。

## 构建与运行

克隆仓库后执行：

```bash
git clone https://github.com/zanglikun/mac-dock-window-preview.git
cd mac-dock-window-preview
./scripts/build-app.sh
open "dist/窗口悬浮预览.app"
```

构建脚本会生成 Release 版本、组装 `.app` 并在本机完成签名。首次运行时，请按系统提示授予上述两项权限；如果授权后仍无响应，退出应用后重新打开。

也可以只编译 Swift Package：

```bash
swift build
```

## 测试

运行窗口匹配、最小化卡片、截图缓存、Dock 热区和键盘循环检查。加上 `--ui` 会临时打开一个测试面板，验证跨行选择后实际发生滚动。

```bash
swiftc Sources/DockWindowPreview/PanelLayout.swift \
  Sources/DockWindowPreview/DockWindowPreviewApp.swift \
  Sources/DockWindowPreview/WindowSelection.swift \
  Sources/DockWindowPreview/WindowInventory.swift \
  Sources/DockWindowPreview/ThumbnailCache.swift \
  Sources/DockWindowPreview/HoverPreviewCache.swift \
  Tests/DockWindowPreviewTests/PanelLayoutTests.swift \
  -o .build/panel-layout-checks
.build/panel-layout-checks --ui
```

## 实现

- `Accessibility` 识别 Dock 项、匹配窗口并执行切换。
- `CoreGraphics` 事件监听在预览显示时接管 `Ctrl+Tab`，避免前台应用同时响应该快捷键。
- `ScreenCaptureKit` 枚举当前桌面窗口并生成缩略图。
- `SwiftUI` 和 `AppKit` 构建非激活式悬浮面板与菜单栏应用。

所有窗口信息和缩略图都只在本机内存中处理，应用不上传数据，也不保存截图文件。

## 已知限制

- 这是覆盖在系统 Dock 附近的独立面板，不会修改 Dock 本身。
- 面板列出当前桌面符合筛选条件的可见窗口，以及应用通过辅助功能提供的有标题的最小化标准窗口。
- 受保护内容、近乎纯色的黑白画面或截图失败的窗口显示标题和占位图标。截图成功后缓存 30 秒，单窗截图失败或没有可用画面时等待 4 秒才允许重试。
- 如果系统提供的信息无法区分两个窗口，选择时面板会保留，并提示无法确定目标。
- 浏览器标签页不是独立窗口，不会单独出现在预览中。

## 贡献

欢迎提交 Issue 或 Pull Request。提交代码前请先运行上述检查，并确保 `swift build` 通过。

## 许可证

本项目基于 [MIT License](LICENSE) 开源。
