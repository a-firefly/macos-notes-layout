# 领域文档

项目采用单一领域上下文。探索代码前，阅读根目录的 `GLOSSARY.md`
和 `docs/adr/` 中与当前任务相关的架构决策记录。

文件缺失时静默继续。待术语或决策明确后，由 domain-modeling 按需创建。

任务标题、重构建议、假设和测试名称沿用术语表中的用词。
遇到未收录的概念，先核实项目用语，确有缺口时留给 domain-modeling 补充。

方案与已有架构决策冲突时，明确指出决策编号、冲突点和重新讨论的理由。

## 当前领域边界

一个工作区对应一个窗口中的阅读状态。核心问题是用户在阅读时切换辅助面板，
如何避免正文重新换行、滚动位置跳动或丢失选区。用户主动调整窗口或分隔线时，
则允许改变阅读宽度。具体操作与验收场景见[产品文档](../product.md)。

当前只有随应用分发的示例内容。`demo.md` 的文字属于展示数据，不能据此推导
笔记存储、目录树或同步规则。代码中的 editor 指中央区域，当前只提供阅读能力。

## 工作区用语

| 术语 | 含义 | 代码对应 |
| --- | --- | --- |
| 工作区 | 一个窗口内的导航器、阅读区和检查器，拥有独立布局和切换状态 | `ContentView`、`WorkspaceViewController` |
| 侧栏 | 左侧导航器或右侧检查器。隐藏时保留设定宽度，实际占位归零 | `WorkspacePane`、`WorkspaceLayout` |
| 侧栏占位 | 可见面板宽度加一条分隔线。动画期间按当帧计算 | `navigatorExtent`、`inspectorExtent` |
| 阅读区 | 扣除两侧占位后的中央区域，含外留白及滚动条 | `editorWidth`、`NoteBodyView` |
| 正文宽度 | 正文框的外宽，包含框内两侧各 24 pt 内边距。文字可排版宽度还要扣除 48 pt | `noteWidth`、`NoteView` |
| 滚动条占位 | 滚动视图宽度与可用内容宽度之差，覆盖式滚动条通常为零 | `ScrollViewportReader`、`scrollerWidth` |
| 宽度基准 | 计算不同侧栏组合所共用的参考宽度，决定收起侧栏后哪些空间留给阅读区 | `widthWithoutPanes` |
| 首选左边缘 | 窗口为避开屏幕右边界而左移前希望保留的横坐标 | `WorkspaceWindowCoordinator.placement` |

## 布局约束与状态变化

以下尺寸均为 pt。窗口内容宽度与屏幕上的窗口外框宽度分别计算。

- 阅读区宽度 = 窗口内容宽度 − 导航器占位 − 检查器占位。
- 最小阅读区宽度 = 400 + 2 × 40 + 滚动条占位。最小内容宽度还要加上可见侧栏占位。
- 正文框上限为 800。达到上限后，多余空间形成可供侧栏使用的留白。
  正文较窄时，收起侧栏需要同步缩窗，以免文字重新排版。
- 单纯切换侧栏沿用宽度基准。手动调窗、拖动分隔线或滚动条占位变化会重新计算布局。
  窗口已因展开侧栏而加宽，且正文仍达上限时，手动调宽需保留原先由留白承担的部分，
  由 `manualExpansion` 记录相关侧栏及宽度。
- 在窗口模式下按当前屏幕可见范围判断能否展开。在全屏下只使用现有宽度，
  由 `fullScreenNoteWidth` 约束正文，退出时按窗口模式快照和实际宽度恢复。

## 修改时的检查路径

1. 宽度计算与可见性组合从 [WorkspaceLayout](../../notes/WorkspaceLayout.swift) 入手。
   `toggling` 只生成候选布局，能否显示及是否替换另一栏由
   [WorkspaceViewController](../../notes/WorkspaceViewController.swift) 的 `targetLayout` 判断。
2. 检查动画时区分目标布局与屏幕当前帧。切换开始即更新 `layout`，
   [WorkspacePaneAnimator](../../notes/WorkspacePaneAnimator.swift) 提供过渡尺寸。
   切换中收到的滚动条占位变化延后处理。系统拒绝扩窗时应回退，外部调窗时按实际尺寸重新计算。
3. 检查窗口位置与屏幕边界时看 [WorkspaceWindowCoordinator](../../notes/WorkspaceWindowCoordinator.swift)。
   用户手动移动或调整宽度后，后续切换尊重新位置。
4. 检查滚动和选区时看 [WorkspaceView](../../notes/WorkspaceView.swift) 的视图生命周期。
   工具栏刷新和侧栏切换应复用中央视图。验收时同时检查真实正文框与模型尺寸。
