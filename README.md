# Notes · macOS 笔记应用分栏样板

用 SwiftUI 和 AppKit 实现经典的三栏笔记窗口。这个样板关注一个阅读细节：**读到一半打开侧栏，眼前这段文字还能保持原来的换行、滚动位置和选区吗？**

```text
┌──────────────┬─────────────────────────────────────────────┬──────────────┐
│              │     ‹  ›  notes      [ 搜索 ]       ⓘ       │              │
│   导航器     │     ┌─────────────────────────────────┐     │   检查器     │
│              │     │                                 │     │              │
│   200–400 pt │     │         正文 400–800 pt         │     │   220–360 pt │
│              │     │                                 │     │              │
│              │     └─────────────────────────────────┘     │              │
└──────────────┴─────────────────────────────────────────────┴──────────────┘
```

两侧面板可独立开合，也可以拖动分隔线调宽。搜索框始终对准**阅读区中心**，即使只打开一侧面板，也能和下方正文保持对齐。

## 跑起来试试

工程部署目标为 macOS 26.6，使用 Xcode 27.3 验证，无第三方依赖。

```sh
git clone https://github.com/a-firefly/macos-notes-layout.git
cd macos-notes-layout
open notes.xcodeproj
```

选择 `notes` scheme 和 `My Mac`，按 ⌘R 运行。如果 Xcode 提示签名问题，在 Signing & Capabilities 中选择自己的团队或本地运行签名。

1. 启动时左栏展开、右栏收起。滚到长文中间，选中跨行的一句话。
2. 点击工具栏最右侧的检查器开关，观察选区、换行和绿色正文边框。再收起检查器，看看窗口如何恢复。
3. 拖动分隔线改变阅读区宽度。此时允许正文重新换行。再次开合侧栏，观察布局如何沿用新的宽度。
4. 进入全屏，试着同时打开两栏。空间不足时，留意开关的提示文字。

## 为什么打开 260 pt 的检查器，窗口只加宽 222 pt？

默认窗口宽 1200 pt。导航器和分隔线占 281 pt，阅读区还剩 919 pt。扣除 800 pt 的正文框和两侧各 40 pt 的最小留白，还有 **39 pt** 可以利用。

检查器连同分隔线需要 261 pt。假设滚动条不占宽、屏幕空间充足，窗口只需补足 `261 − 39 = 222 pt`，最终宽 **1422 pt**。整个过程中，正文框保持 800 pt。

如果窗口右侧空间不够，应用会尝试向左移动窗口。全屏时窗口尺寸固定。两栏无法共存时，应用会尝试用目标侧栏替换另一栏。连单栏也放不下时，对应开关会禁用。

## 从哪里读代码

| 想了解的行为 | 入口 |
| --- | --- |
| 四种侧栏组合如何共用宽度基准 | [WorkspaceLayout.swift](notes/WorkspaceLayout.swift) |
| 何时允许展开、替换或禁用侧栏 | [WorkspaceViewController.swift](notes/WorkspaceViewController.swift) 中的 `targetLayout(for:)` |
| 窗口如何避开屏幕边界、恢复位置 | [WorkspaceWindowCoordinator.swift](notes/WorkspaceWindowCoordinator.swift) |
| 侧栏和窗口如何同步过渡 | [WorkspacePaneAnimator.swift](notes/WorkspacePaneAnimator.swift) |
| 如何复用阅读视图、布局工具栏 | [WorkspaceView.swift](notes/WorkspaceView.swift) · [EditorLocationToolbar.swift](notes/EditorLocationToolbar.swift) |

当前样板以纯文本显示内置的 [demo.md](demo.md)，支持滚动和选择文字。可替换这个文件来测试自己的长文。侧栏内容、历史和详情按钮是占位界面，搜索框仅接受输入。尚未实现笔记编辑、保存、检索或 Markdown 渲染。

## 测试

在项目根目录运行布局和控制器测试。

```sh
xcodebuild test -project notes.xcodeproj -scheme notes \
  -destination 'platform=macOS' -only-testing:notesTests -parallel-testing-enabled NO
```

若要验证真实窗口中的工具栏对齐、正文尺寸和分隔线拖动，可在 Xcode 中按 ⌘U 运行包含 [UI 测试](notesUITests/notesUITests.swift) 的完整测试套件。

更多细节见[产品行为与验收场景](docs/product.md)和[布局术语与约束](docs/agents/domain.md)。
