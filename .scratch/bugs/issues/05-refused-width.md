Status: resolved
Type: task
Category: bug
Severity: low
Created: 2027-01-01
Resolved: 2027-01-01

# BUG-05 整数扩窗被拒 1 pt 仍视为成功

## 问题描述

- 环境与版本：macOS，基线 553a298。尺寸单位为 pt。
- 影响范围：阅读工作区窗口布局。
- 复现步骤：宽 1421 时打开检查器，模拟窗口拒绝扩至 1422。
- 预期行为与验收标准：回退到 1421 并报告失败，小数目标正常取整仍成功。
- 实际行为：拒绝扩窗的 NSWindow 返回后模型宽 1422，检查器显示。

## Comments

- 2027-01-01 全仓审查确认，领取修复和回归验证。初步定位为统一允许 1 pt 误差掩盖了整数目标被拒。
- 2027-01-01 修复前已在独立应用标识副本复现，修复后回归通过。相关问题见 [BUG-06](06-height-only.md)。

## Answer

- 根因：统一允许 1 pt 误差掩盖了整数目标被拒。
- 修复方案与涉及文件：WorkspacePaneAnimator。只接受目标宽度到向上取整值之间的尺寸，整数目标需准确匹配。
- 回归测试与验证结果：按上方步骤复测，模拟拒绝 1 pt 扩窗后正确回退，小数分隔线场景仍可连续开合。自动化用例为 refusedWindowExpansionRollsBackAndReportsFailure。
- 复测命令：在工程根目录运行 `xcodebuild test -project notes.xcodeproj -scheme notes -destination 'platform=macOS' -only-testing:notesTests -parallel-testing-enabled NO`。
- 验证边界：通过 NSWindow 子类模拟系统拒绝。
