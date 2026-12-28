# 本地 Markdown 任务跟踪

每个功能使用 `.scratch/<feature>/` 下的独立目录。

- 规格写入 `spec.md`。
- 每个实现任务单独写入 `issues/NN-<slug>.md`，从 01 开始编号。
- 文件顶部用 `Status:` 记录状态，取值见 `triage-labels.md`。
- 讨论按时间追加到文件末尾的 `## Comments` 下。
- 发布时按需创建目录和文件。读取时按路径或功能内编号定位。

## Wayfinder

在功能目录的 `map.md` 中记录笔记、已有决定和待解问题。
每个子任务使用独立的 `issues/NN-<slug>.md`，正文写明问题。

- `Type:` 取 research、prototype、grilling 或 task。
- `Blocked by: NN, NN` 列出依赖，全部 resolved 后解除阻塞。
- 按编号领取首个未解决、未阻塞且未领取的任务，先保存 `Status: claimed`。
- 完成时将答案追加到 `## Answer`，设置 `Status: resolved`，
  并在 `map.md` 的 `## Decisions so far` 下添加摘要和链接。
