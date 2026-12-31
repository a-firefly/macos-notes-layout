Status: resolved
Type: task

# 定位并修复拖动分隔线后收起侧栏又展开

复现导航器向右 10pt、检查器向左 10pt 后隐藏侧栏的行为。
说明共同原因，修复并验证隐藏状态和再次展开后的设定宽度。

## Comments

- 开始建立真实界面回归测试。
- 整数 10pt 的真实鼠标测试在宽、窄窗口均通过；向分隔线回调注入 10.75pt 后，两侧稳定复现收起再展开。
- 原因已在修改前说明：目标 589.25pt 被 AppKit 取整为 590pt，超过原先 0.5pt 容差，动画返回 rejected，控制器恢复 original 布局。
- 10.25pt 的再次展开还会受到上一轮取整误差影响：目标 881pt 实际请求累积成 881.25pt，最终得到 882pt 并回滚。
- 修复采用绝对内容宽度转换窗口外框，完成校验允许 1pt 取整差；初始 6 个回归场景已转绿，Release 构建通过，正在运行增强后的全量测试。

## Answer

已修复 `WorkspacePaneAnimator.advance`：每帧从模型内容宽度转换窗口外框，避免上一轮取整误差累计；最终宽度校验允许 AppKit 的 1pt 取整差，真实拒绝尺寸变更时仍保留原有回滚。

验证结果：

- 修改前，小数拖动 10.75pt 后隐藏导航器/检查器均失败，日志 `/private/tmp/notes-sidebar-reopens-controller-red.log`。注入的是分隔线手势坐标，调用真实控制器、真实 AppKit 窗口及动画路径。
- 修改后，两侧分别覆盖 10、10.25、10.5、10.75pt，每组连续开合三轮，检查显隐、正文宽度、设定宽度及窗口尺寸不累积偏差；全部通过。
- 全量 40 项布局/窗口测试通过；UI 的两侧真实鼠标拖动及工具栏隐藏/展开场景通过；Release 构建通过。
- 全量 UI 中，原有 `sidebarKeepsRenderedNoteSize(scrollerStyle:)` 的 Always/WhenScrolling 两个场景在检查前置正文 800pt 时得到 400pt。单独重跑及未修改 HEAD 隔离副本均同样失败，未纳入本次侧栏修复范围。基线副本由 `git archive HEAD` 创建于 `/private/tmp/notes-sidebar-baseline`，日志 `/private/tmp/notes-sidebar-baseline-ui.log`。
- 全量测试日志 `/private/tmp/notes-sidebar-reopens-tests.log`，Release 日志 `/private/tmp/notes-sidebar-reopens-release.log`。

定向回归命令：

```sh
xcodebuild test -project notes.xcodeproj -scheme notes \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath /private/tmp/notes-sidebar-reopens-dd \
  -parallel-testing-enabled NO \
  '-only-testing:notesTests/WorkspaceViewControllerTests/hidingPaneAfterDividerDragKeepsItHidden(pane:distance:)'
```
