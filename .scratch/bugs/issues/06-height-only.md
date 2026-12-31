Status: resolved
Type: task
Category: bug
Severity: low
Created: 2027-01-01
Resolved: 2027-01-01

# BUG-06 只调整高度导致再次展开多出 1 pt

## 问题描述

- 环境与版本：macOS，基线 553a298。尺寸单位为 pt。
- 影响范围：阅读工作区窗口布局。
- 复现步骤：窗口宽 881，导航器拖宽 10.75，收起后仅增加高度再展开。
- 预期行为与验收标准：阅读区宽度不变，窗口恢复至 881。
- 实际行为：真实窗口配合模拟手势，阅读区从 589.25 变到 590，窗口恢复为 882。

## Comments

- 2027-01-01 全仓审查确认，领取修复和回归验证。初步定位为用未取整的模型宽度识别用户调宽。
- 2027-01-01 修复前已在独立应用标识副本复现，修复后回归通过。相关问题见 [BUG-05](05-refused-width.md)。

## Answer

- 根因：用未取整的模型宽度识别用户调宽。
- 修复方案与涉及文件：WorkspaceViews、WorkspaceViewController。以容器前后真实宽度判断横向变化，单纯调高仅刷新视图。
- 回归测试与验证结果：按上方步骤复测，导航器和检查器在四种位移下都能连续三轮收起、调高、展开并恢复原宽度和位置。自动化用例为 hidingPaneAfterDividerDragKeepsItHidden。
- 复测命令：在工程根目录运行 `xcodebuild test -project notes.xcodeproj -scheme notes -destination 'platform=macOS' -only-testing:notesTests -parallel-testing-enabled NO`。
- 验证边界：控制器测试使用模拟手势和真实窗口。
