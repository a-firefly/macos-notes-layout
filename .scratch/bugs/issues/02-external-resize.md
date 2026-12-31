Status: resolved
Type: task
Category: bug
Severity: medium
Created: 2027-01-01
Resolved: 2027-01-01

# BUG-02 扩窗取消后仍使用旧宽度

## 问题描述

- 环境与版本：macOS，基线 553a298。尺寸单位为 pt。
- 影响范围：阅读工作区窗口布局。
- 复现步骤：在 1200 宽的模拟屏幕上展开检查器，动画中把窗口移至 x=300 并调至宽 850。
- 预期行为与验收标准：取消后按 850 布局，阅读区宽 569。
- 实际行为：实际窗口宽 850，模型宽 761，阅读区宽 480。

## Comments

- 2027-01-01 全仓审查确认，领取修复和回归验证。初步定位为窗口保留外部尺寸，控制器却无条件恢复旧布局。
- 2027-01-01 修复前已在独立应用标识副本复现，修复后回归通过。相关问题见 [BUG-06](06-height-only.md)。

## Answer

- 根因：窗口保留外部尺寸，控制器却无条件恢复旧布局。
- 修复方案与涉及文件：WorkspaceViewController、WorkspacePaneAnimator。取消动画时识别外部调宽，并按真实宽度重建原侧栏组合。
- 回归测试与验证结果：按上方步骤复测，窗口和模型均宽 850，阅读区宽 569。自动化用例为 unsafeExpansionRespectsExternalMoveAndResize。
- 复测命令：在工程根目录运行 `xcodebuild test -project notes.xcodeproj -scheme notes -destination 'platform=macOS' -only-testing:notesTests -parallel-testing-enabled NO`。
- 验证边界：使用真实 NSWindow 和模拟屏幕边界，未切换物理显示器。
