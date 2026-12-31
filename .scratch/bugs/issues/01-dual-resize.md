Status: resolved
Type: task
Category: bug
Severity: medium
Created: 2027-01-01
Resolved: 2027-01-01

# BUG-01 双栏调宽后收起一栏时窗口跳变

## 问题描述

- 环境与版本：macOS，基线 553a298。尺寸单位为 pt。
- 影响范围：阅读工作区窗口布局。
- 复现步骤：从无侧栏宽 1000 展开双栏，调宽至 1622 后收起检查器。
- 预期行为与验收标准：进度 0 时窗口仍为 1622，阅读区仍为 1080，收起任一栏均不压缩阅读区。
- 实际行为：AppKit 窗口测试的首帧为 1461，阅读区为 919。

## Comments

- 2027-01-01 全仓审查确认，领取修复和回归验证。初步定位为关闭一栏清除了两栏共用的调宽记录。
- 2027-01-01 修复前已在独立应用标识副本复现，修复后回归通过。相关问题见 [BUG-03](03-width-boundary.md)。

## Answer

- 根因：关闭一栏清除了两栏共用的调宽记录。
- 修复方案与涉及文件：WorkspaceLayout。记录调宽时的阅读区宽度，仅保留仍展开的侧栏份额。
- 回归测试与验证结果：按上方步骤复测，两种关闭次序均从 1622 开始，阅读区保持 1080。两栏收起后为 1200，重开按可用留白计算。自动化用例为 closingAfterWideningBothPanesStartsAtCurrentFrame、reopeningAfterManualResizeUsesFreedMargins。
- 复测命令：在工程根目录运行 `xcodebuild test -project notes.xcodeproj -scheme notes -destination 'platform=macOS' -only-testing:notesTests -parallel-testing-enabled NO`。
- 验证边界：注入动画进度，未逐帧录屏。
