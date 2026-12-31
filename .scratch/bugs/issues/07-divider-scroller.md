Status: resolved
Type: task
Category: bug
Severity: low
Created: 2027-01-01
Resolved: 2027-01-01

# BUG-07 拖动时丢失滚动条占位

## 问题描述

- 环境与版本：macOS，基线 553a298。尺寸单位为 pt。
- 影响范围：阅读工作区窗口布局。
- 复现步骤：开始拖动分隔线，切换为常显滚动条后结束拖动。
- 预期行为与验收标准：拖动后模型占位与滚动视图一致。
- 实际行为：真实 NSScrollView 配合模拟手势，实际占用 17，模型为 0。

## Comments

- 2027-01-01 全仓审查确认，领取修复和回归验证。初步定位为手势开始时的旧快照覆盖了已更新的滚动条占位。
- 2027-01-01 修复前已在独立应用标识副本复现，修复后回归通过。相关问题见 [BUG-04](04-fullscreen.md)。

## Answer

- 根因：手势开始时的旧快照覆盖了已更新的滚动条占位。
- 修复方案与涉及文件：WorkspaceViewController。滚动条占位变化时同步刷新拖动起点的布局快照。
- 回归测试与验证结果：按上方步骤复测，切换为常显并结束拖动后，模型记录与实际滚动条占位相等。自动化用例为 scrollerChangeDuringDividerDragUpdatesSnapshot。
- 复测命令：在工程根目录运行 `xcodebuild test -project notes.xcodeproj -scheme notes -destination 'platform=macOS' -only-testing:notesTests -parallel-testing-enabled NO`。
- 验证边界：真实 NSScrollView 配合模拟拖动手势。
