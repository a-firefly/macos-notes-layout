# 任务分诊标签

分诊时各选一个分类和一个状态。用 `Category: bug` 表示已有行为异常，
用 `Category: enhancement` 表示新功能或改进。`Type:` 仍表示 Wayfinder 任务类型。

## 五个分诊状态

在文件顶部保留一行 `Status:`，变更时替换其值。

- `needs-triage` 等待维护者评估
- `needs-info` 等待报告者补充信息
- `ready-for-agent` 需求完整，可由代理独立实现
- `ready-for-human` 需要人工实现
- `wontfix` 决定不处理

收到报告从 `needs-triage` 开始。缺少关键信息时转为 `needs-info`，补充后重新分诊。
确认问题、复现条件和验收标准后，根据处理人选择对应的 ready 状态。
分诊结果不授予额外的修改权限。

## 执行和结案

本地任务沿用 Wayfinder 的两个执行状态。它们不参与上述五个标签的分诊筛选。

- `claimed` 已领取，正在排查、修复或验证。领取时在 Comments 记录日期和当前工作。
- `resolved` 已完成。Bug 须满足[结案条件](bug-tracking.md)。

开始处理就绪任务时改为 `claimed`。暂停时记录进度和下一步，交回相应的就绪状态，
缺信息则转为 `needs-info`。再次出现同一问题时保留历史，回到 `needs-triage`。
