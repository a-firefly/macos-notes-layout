Status: resolved
Type: task
Category: bug
Severity: medium
Created: 2027-01-01
Resolved: 2027-01-01

# BUG-03 正文恰达上限时未回收扩窗宽度

## 问题描述

- 环境与版本：macOS，基线 553a298。尺寸单位为 pt。
- 影响范围：阅读工作区窗口布局。
- 复现步骤：无侧栏宽 880，开检查器、调宽 1、再收起。
- 预期行为与验收标准：恢复至 881，滚动条占宽时也遵循相同规则。
- 实际行为：Swift 模型得到 1142。

## Comments

- 2027-01-01 全仓审查确认，领取修复和回归验证。初步定位为保留扩窗来源的判断遗漏等于上限的情况。
- 2027-01-01 修复前已在独立应用标识副本复现，修复后回归通过。相关问题见 [BUG-01](01-dual-resize.md)。

## Answer

- 根因：保留扩窗来源的判断遗漏等于上限的情况。
- 修复方案与涉及文件：WorkspaceLayout。将正文恰达上限纳入手动调宽的计算。
- 回归测试与验证结果：按上方步骤复测，初始宽 880 和 881 的结果分别为 881 和 882，另测 17 pt 滚动条占位。自动化用例为 wideningAtFullNoteBoundaryPreservesExpansion。
- 复测命令：在工程根目录运行 `xcodebuild test -project notes.xcodeproj -scheme notes -destination 'platform=macOS' -only-testing:notesTests -parallel-testing-enabled NO`。
- 验证边界：纯布局模型验证。
