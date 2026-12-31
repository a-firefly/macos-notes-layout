# 本地 Markdown 任务跟踪

每个功能使用 `.scratch/<feature>/` 下的独立目录。

- 规格写入 `spec.md`。
- 每个实现任务单独写入 `issues/NN-<slug>.md`，从 01 开始编号。
- 文件顶部用 `Status:` 记录状态，取值见[分诊规则](triage-labels.md)。
- 讨论按时间追加到 `## Comments` 下，结论写入 `## Answer`。
- 发布时按需创建目录和文件。读取时按路径或功能内编号定位。

## Bug 集合

`.scratch/bugs/` 是跨功能的长期任务集合。每个新 Bug 使用
`.scratch/bugs/issues/NN-<slug>.md`，从 01 开始，取现有最大编号加一，至少两位，不复用。
`BUG-01` 对应该目录下编号 01 的文件，其他功能的 01 仍按各自路径定位。
建单前检查编号冲突。以任务文件为准，状态变化时同步[索引](../../.scratch/bugs/README.md)。
历史记录保留原路径。模板和归档步骤见 [Bug 记录与归档规范](bug-tracking.md)。

## Wayfinder

仅在需要拆分调查时使用。不要把整个 `bugs/` 集合作为 Wayfinder 的领取队列。
复杂 Bug 可另建 `.scratch/bug-NN-<slug>/`，主单与 `map.md` 互链。
子任务编号和依赖只在该目录内生效，最终修复和验收结论回填主单。

在功能目录的 `map.md` 中记录笔记、已有决定和待解问题。
每个子任务使用独立的 `issues/NN-<slug>.md`，正文写明问题。

- `Type:` 取 research、prototype、grilling 或 task。
- `Blocked by: NN, NN` 列出依赖，全部 resolved 后解除阻塞。
- 按编号领取首个未解决、未阻塞且未领取的任务，先保存 `Status: claimed`。
- 完成时将答案追加到 `## Answer`，设置 `Status: resolved`，
  并在 `map.md` 的 `## Decisions so far` 下添加摘要和链接。
