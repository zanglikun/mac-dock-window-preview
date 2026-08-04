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

- 悬停 Dock 应用图标即可查看窗口缩略图。
- 默认高亮当前主窗口，也就是直接点击该 Dock 图标时系统会唤起的窗口。
- 点击缩略图切换到对应窗口；点击其他窗口后，已有缩略图的位置不会互换。
- 支持 `Ctrl+Tab` 按顺序循环选择窗口，`Ctrl+Shift+Tab` 反向选择，松开 `Ctrl` 即激活高亮窗口。
- 根据窗口数量自适应排列，超过两行后可滚动查看。
- 在预览面板中直接正常退出当前应用。
- 支持底部、左侧和右侧 Dock，以及多显示器环境。
- 使用鼠标事件、轻量元数据校验和缩略图缓存减少系统开销。

## 使用方式

1. 将鼠标停在 Dock 中正在运行的应用图标上。
2. 预览面板弹出后，带高亮边框的卡片是该应用当前的主窗口。
3. 可以直接点击卡片切换，也可以按住 `Ctrl` 并重复按 `Tab` 循环高亮；同时按住 `Shift` 可反向循环。
4. 松开 `Ctrl` 后，应用会激活当前高亮的窗口并收起预览面板。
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

运行布局、窗口筛选、缩略图质量、稳定排序和键盘循环检查：

```bash
swiftc Sources/DockWindowPreview/PanelLayout.swift \
  Sources/DockWindowPreview/WindowSelection.swift \
  Tests/DockWindowPreviewTests/PanelLayoutTests.swift \
  -o .build/panel-layout-checks
.build/panel-layout-checks
```

## 实现

- `Accessibility` 识别 Dock 项、匹配窗口并执行切换。
- `CoreGraphics` 事件监听在预览显示时接管 `Ctrl+Tab`，避免前台应用同时响应该快捷键。
- `ScreenCaptureKit` 枚举当前桌面窗口并生成缩略图。
- `SwiftUI` 和 `AppKit` 构建非激活式悬浮面板与菜单栏应用。

所有窗口信息和缩略图都只在本机内存中处理，应用不上传数据，也不保存截图文件。

## 已知限制

- 这是覆盖在系统 Dock 附近的独立面板，不会修改 Dock 本身。
- 只展示当前桌面中有标题的标准窗口；最小化窗口不会显示。
- 某些受保护内容无法被 ScreenCaptureKit 捕获，因此会被过滤。
- 浏览器标签页不是独立窗口，不会单独出现在预览中。

## 贡献

欢迎提交 Issue 或 Pull Request。提交代码前请先运行上述检查，并确保 `swift build` 通过。

## 许可证

本项目基于 [MIT License](LICENSE) 开源。
