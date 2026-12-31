Status: resolved
Type: task

# 修复历史按钮组侵入导航器

## Comments

- 原实现对齐占位被 `maximumLeadingSpace` 截短，而显示只受 750pt 总宽度门槛控制。
- 先补真实界面回归，再以完整对齐所需空间决定是否显示按钮组。
- 修改前真实 UI 测试复现：按钮左边缘 x=371，导航器右边缘 x=434，向导航器侵入 63pt。日志 `/private/tmp/notes-history-toolbar-red.log`。

## Answer

`EditorLocationToolbar.leadingSpace` 改为可选值。未取得工具栏坐标或完整对齐占位超出预算时，不渲染按钮和占位；坐标读取器继续参与布局更新。空间足够时使用完整占位，不再截短，因此不会为了显示历史按钮而侵入导航器。

产品文档同步记录空间不足整组隐藏、恢复后自动显示的规则。

验证：

- 新增真实界面回归覆盖 Always/WhenScrolling 两种滚动条样式；缩窄窗口、重新加宽、导航器从 280pt 拖宽到 400pt，再缩窄到 220pt，检查按钮隐藏/恢复、实际位置、搜索框和侧栏开关可达。
- 最终两个参数场景通过：`/private/tmp/notes-history-toolbar-final-ui.log`。鼠标调窗只验证目标宽度区间（±30pt），对齐断言始终使用实际按钮及导航器 frame。
- 40 项布局/窗口测试通过；原有两侧分隔线拖动/隐藏、正文尺寸和最小窗口工具栏 UI 共 5 个参数场景通过，见 `/private/tmp/notes-history-toolbar-tests.log`。该组合运行仅新测试过严的鼠标落点前置条件失败一次，调整为上述宽度区间后定向重跑通过。
- 上一轮已在未修改 HEAD 验证同样失败的 `sidebarKeepsRenderedNoteSize(scrollerStyle:)` 两个场景本轮跳过，未声称全套测试通过。
- Release 构建通过：`/private/tmp/notes-history-toolbar-release.log`。

定向回归命令：

```sh
xcodebuild test -project notes.xcodeproj -scheme notes \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath /private/tmp/notes-sidebar-reopens-dd \
  -parallel-testing-enabled NO \
  '-only-testing:notesUITests/notesUITests/locationControlsStayInsideReadingArea(scrollerStyle:)'
```
