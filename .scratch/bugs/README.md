# Bug 索引

[记录与归档规范](../../docs/agents/bug-tracking.md) · [分诊规则](../../docs/agents/triage-labels.md)

每个 Bug 保留一行，标题链接到任务原文。状态以原文为准。历史单沿用原目录名，新增编号从 BUG-01 开始。

## 未结案

| 编号 | 问题 | 状态 | 严重程度 | 下一步 |
| --- | --- | --- | --- | --- |

## 已结案

| 编号 | 问题 | 状态 | 结论 |
| --- | --- | --- | --- |
| sidebar-reopens | [拖动分隔线后侧栏收起又展开](../sidebar-reopens/issues/01-fix-sidebar-reopens.md) | resolved | 改用绝对内容宽度设置窗口，允许 AppKit 的 1 pt 取整误差。修复提交 `0ddad99`。 |
| BUG-01 | [双栏调宽后收起一栏时窗口跳变](issues/01-dual-resize.md) | resolved | 记录调宽时的阅读区宽度，仅保留仍展开的侧栏份额。 |
| BUG-02 | [扩窗取消后仍使用旧宽度](issues/02-external-resize.md) | resolved | 取消动画时识别外部调宽，并按真实宽度重建原侧栏组合。 |
| BUG-03 | [正文恰达上限时未回收扩窗宽度](issues/03-width-boundary.md) | resolved | 将正文恰达上限纳入手动调宽的计算。 |
| BUG-04 | [滚动条占位增大导致全屏布局超宽](issues/04-fullscreen.md) | resolved | 固定全屏可用宽度，按剩余阅读空间判断候选布局。容不下最小阅读区时先收起检查器，仍不足再收起导航器。 |
| BUG-05 | [整数扩窗被拒 1 pt 仍视为成功](issues/05-refused-width.md) | resolved | 只接受目标宽度到向上取整值之间的尺寸，整数目标需准确匹配。 |
| BUG-06 | [只调整高度导致再次展开多出 1 pt](issues/06-height-only.md) | resolved | 以容器前后真实宽度判断横向变化，单纯调高仅刷新视图。 |
| BUG-07 | [拖动时丢失滚动条占位](issues/07-divider-scroller.md) | resolved | 滚动条占位变化时同步刷新拖动起点的布局快照。 |
