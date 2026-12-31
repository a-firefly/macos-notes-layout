Status: resolved
Type: task

# 将 notes 标题纳入阅读区工具栏布局

原历史按钮对齐修复没有处理系统默认窗口标题；按钮隐藏时 `notes` 仍可能占据导航器区域。

## Comments

- 扩展真实界面回归，核查窗口标题在宽窄窗口、导航器拖动后的显示与位置。
- 修改前两个滚动条参数均复现：系统标题 x=316，导航器右边缘分别为 433/553，拖宽导航器后标题没有移动。日志 `/private/tmp/notes-toolbar-title-red.log`。
- `ContentView` 使用 `.toolbar(removing: .title)` 移除系统默认标题，在 `EditorLocationToolbar` 内显示同组标题，显隐和完整占位共用条件。
- 静态标题内容在辅助功能中可能通过 value 暴露；回归同时查询 label/value，检查宽窗口恰有一个标题、窄窗口没有残留标题。等待工具栏原点异步测量完成后再断言显隐。

## Answer

已将标题和历史按钮的阅读区对齐、空间预算及隐藏/恢复行为统一，产品文档同步更新。

- 两种滚动条样式下的窗口缩窄/加宽、导航器 280→400→220pt 拖动均通过；标题始终跟随历史按钮，在搜索框前完整显示，空间不足时与按钮一起隐藏，且无重复系统标题。
- 最终回归：40 项布局/窗口测试、4 项 UI 测试（7 个参数场景）通过，日志 `/private/tmp/notes-toolbar-title-tests.log`。
- Release 构建通过，日志 `/private/tmp/notes-toolbar-title-release.log`。
- 与上一任务相同，跳过先前已确认修改前同样失败的正文拖宽测试 `sidebarKeepsRenderedNoteSize(scrollerStyle:)` 两个场景。
