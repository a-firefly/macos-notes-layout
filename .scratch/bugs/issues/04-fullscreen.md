Status: resolved
Type: task
Category: bug
Severity: medium
Created: 2027-01-01
Resolved: 2027-01-01

# BUG-04 滚动条占位增大导致全屏布局超宽

## 问题描述

- 环境与版本：macOS，基线 553a298。尺寸单位为 pt。
- 影响范围：阅读工作区窗口布局。
- 复现步骤：双栏全屏宽 1024，滚动条占位由 0 变成 15。
- 预期行为与验收标准：始终使用实际全屏宽度并允许收起侧栏。
- 实际行为：模型宽度变成 1037。

## Comments

- 2027-01-01 全仓审查确认，领取修复和回归验证。初步定位为把最小阅读宽与侧栏之和当作全屏真实宽度。
- 2027-01-01 修复前已在独立应用标识副本复现，修复后回归通过。相关问题见 [BUG-07](07-divider-scroller.md)。

## Answer

- 根因：把最小阅读宽与侧栏之和当作全屏真实宽度。
- 修复方案与涉及文件：WorkspaceLayout、WorkspaceViewController。固定全屏可用宽度，按剩余阅读空间判断候选布局。容不下最小阅读区时先收起检查器，仍不足再收起导航器。
- 回归测试与验证结果：按上方步骤复测，全屏保持 1024，能继续收起导航器，退出后恢复双栏。自动化用例为 fullScreenGutterCannotGrowWindow、fullScreenGutterChangePreservesWindowAndRestoresPanes。
- 复测命令：在工程根目录运行 `xcodebuild test -project notes.xcodeproj -scheme notes -destination 'platform=macOS' -only-testing:notesTests -parallel-testing-enabled NO`。
- 验证边界：使用真实窗口和滚动视图、模拟全屏通知，未在系统全屏下手动改变分辨率。
