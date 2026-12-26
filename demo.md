# 文件化重构确定方案

- **更新日期**：2026-08-08

> asfasf 
> asfdsfsf
> asdfasfa
> fa
> fa
> sfa
> sfsafasfasfss
|  |  |
- **代码基线**：`swfitdata-to-file` 分支
- **存储原则**：沙盒内文件是唯一业务数据真源；运行状态不得保存第二份可写正文。

## 1. 范围

本次实现：

- Markdown、HTML、笔记本和图片附件文件化；
- sidecar JSON 元数据；
- UUID 笔记本目录、UUID 笔记文件和 UUID 附件文件；
- 每篇笔记独占自己的图片附件；
- GitHub 私有仓库文件树同步；
- 文件事务、同步冲突和异常恢复。

本次不实现：

- GitHub 公开仓库；
- 在 GitHub、Git CLI 或其他编辑器中手工修改同步文件；
- 本地或 Git 历史版本功能；
- 旧 SwiftData 数据和旧 GitHub 数据的迁移、兼容与回滚；
- 多篇笔记共享同一图片附件；
- 沙盒外资料库目录。

以下目标不重要且不紧急，本次不实现，也不安排到当前重构阶段：

- 1 千/1 万篇笔记的规模优化与性能基线；
- 笔记全局搜索；
- 目录/正文/附件分层及按需正文加载。

当前直接从文件真源读取完整资料库快照。后续只有在产品优先级重新确认后，才单独设计上述
能力；当前方案不预留 SQLite 索引。

## 2. 资料库结构

资料库存放在应用沙盒的 Application Support 中：

```text
MdnoteLibrary/
  library.json
  notebooks/
    <notebook-uuid>/
      .notebook.json
      <note-uuid>.md
      <note-uuid>.note.json
      <html-note-uuid>.html
      <html-note-uuid>.note.json
  .attachments/
    <attachment-uuid>.png
  .mdnote/
    sync-state.json
    journal/
    trash/
  .mdnote-sync/
    manifest.json
    revisions/
    tombstones/
```

规则：

- 所有 UUID 路径使用小写标准 UUID；
- 笔记本目录 basename 是 notebook UUID；
- Markdown、HTML 和 note sidecar basename 是 note UUID；
- 标题、时间和笔记本显示名称变化都不触发路径重命名；
- 所有本地图片统一保存在资料库根目录的 `.attachments/`；
- 附件虽然物理集中存储，但每个 attachment UUID 只归属于一篇笔记；
- `.attachments/` 是业务数据真源，并同步到 GitHub；
- `.mdnote/` 只保存本机派生数据和运行状态，不同步；
- `.mdnote-sync/` 保存跨设备同步协议数据，并同步到 GitHub。

## 3. 数据真源与派生数据

业务数据真源：

- `library.json`；
- `.notebook.json`；
- `.md`、`.html` 和 `.note.json`；
- 图片附件原始文件；
- `.mdnote-sync/` 中的 manifest、revision 和 tombstone。

本机派生数据和运行状态：

- 最近选择、窗口、滚动位置和导航状态；
- 同步 checkpoint、待上传队列、冲突和失败重试状态；
- journal、trash 和缓存。

本机运行状态使用 JSON 或 UserDefaults。删除运行状态后，必须能从
资料库文件恢复所有笔记、笔记本、附件关系和同步身份。

## 4. JSON 约定

所有业务 JSON 使用：

- UTF-8；
- 排序后的键；
- UTC ISO 8601 时间，精确到毫秒；
- 文件末尾换行；
- 明确的 `formatVersion`；
- 临时文件写入和原子替换。

需要同步的业务元数据不使用二进制序列化。本方案不引入 SQLite。

### 4.1 `library.json`

```json
{
  "defaultNotebookID": "notebook-uuid",
  "formatVersion": 1,
  "libraryID": "library-uuid"
}
```

默认笔记本由 `defaultNotebookID` 标识。

### 4.2 `.notebook.json`

```json
{
  "createdAt": "2026-08-05T01:00:00.000Z",
  "displayName": "工作",
  “formatVersion”: 1,
  “icon”: “folder”,
  “id”: “notebook-uuid”,
  “updatedAt”: “2026-08-05T01:00:00.000Z”
}
```

notebook UUID 创建后不变。目录 basename 必须与 `id` 一致；修改 `displayName` 不重命名
目录。

### 4.3 Markdown `.note.json`

```json
{
  “attachments”: [
    {
      “byteCount”: 102400,
      “checksum”: “sha256”,
      “contentType”: “image/png”,
      “createdAt”: “2026-08-05T01:05:00.000Z”,
      "fileExtension": "png",
      "id": "attachment-uuid",
      "originalFileName": "设计图.png",
      "pixelHeight": 1080,
      "pixelWidth": 1920
    }
  ],
  "contentKind": "markdown",
  "createdAt": "2026-08-05T01:00:00.000Z",
  "displayTitle": "文件化重构",
  "formatVersion": 1,
  "id": "note-uuid",
  "updatedAt": "2026-08-05T01:05:00.000Z"
}
```

规则：

- note UUID 创建后不变，正文 basename 必须与 `id` 一致；
- `displayTitle` 是从 Markdown 第一条有可见文字的行生成的缓存，正文是权威来源；
- `attachments` 是该笔记独占附件的完整元数据；
- attachment UUID 必须与附件文件 basename 一致；
- `fileExtension` 必须与实际图片类型一致；
- `checksum` 使用 SHA-256；
- 附件原始文件名只保存在 `originalFileName`。

### 4.4 HTML `.note.json`

HTML sidecar 使用相同公共字段，并保存：

```json
{
  “contentKind”: “html”,
  “importBatchID”: “batch-uuid”,
  “importBatchOrder”: 0,
  “sourceFileName”: “example.html”,
  “textEncodingName”: “utf-8”
}
```

HTML 可见文本和预览在读取正文时生成，不保存第二份正文。

## 5. 笔记链接

继续使用现有 UUID 格式：

```markdown
[[显示标题|550E8400-E29B-41D4-A716-446655440000]]
```

规则：

- 显示标题只用于渲染，UUID 是唯一目标；
- 不保存笔记本路径、绝对路径或 Bookmark；
- 启动时根据完整文件快照建立 `note UUID -> 当前文件 URL` 内存映射；
- 移动笔记只改变内存映射中的路径，不修改已有链接；
- 目标缺失时保留原 Markdown，并显示目标不可用；
- 重复 UUID 生成冲突记录，不静默覆盖。

现有 `NoteLinkMarkdown`、`NoteLinkIndex` 和 UUID 解析规则保留，数据源改为文件资料库
快照。

## 6. 图片附件

### 6.1 所有权和路径

- 每个附件只属于一篇 Markdown 笔记；
- 附件不在笔记间共享；
- 附件关系只记录在所属笔记的 `.note.json`；
- 附件统一存储为 `.attachments/<attachment-uuid>.<verified-extension>`；
- 远程 HTTP(S) 图片继续使用 URL，不进入本地附件关系。

Markdown 使用指向资料库公共附件目录的相对路径：

```markdown
![设计图](../../.attachments/6ba7b810-9dad-41d1-80b4-00c04fd430c8.png)
```

解析时先把相对路径规范化到资料库根目录，再验证目标严格位于 `.attachments/`。当前
笔记的 `.note.json` 必须包含该 attachment UUID；其他笔记即使写入同一路径也不能取得
该附件的所有权。随后验证图片类型、尺寸、字节数和 checksum。

### 6.2 导入与导出

导入顺序：

1. 验证真实图片类型、像素和 100 MiB 上限；
2. 生成 attachment UUID；
3. 把 `<attachment-uuid>.<verified-extension>` 写入公共 `.attachments/` staging；
4. 在 `.note.json` 保存附件元数据和原始文件名；
5. 在 Markdown 插入 UUID 相对路径；
6. 通过 journal 原子提交正文、sidecar 和附件；
7. 更新同步待上传状态。

导出附件时恢复经过安全校验的 `originalFileName`。原名为空、非法或与其他导出文件冲突
时，追加 attachment UUID。

### 6.3 删除

附件不共享，因此不维护跨笔记引用计数：

- 删除笔记时，根据其 `.note.json` 中的 attachment UUID 列表删除公共目录中的所属文件，
  然后删除正文和 sidecar；
- 删除图片引用时只检查当前笔记的 Markdown 和 `.note.json`；
- 无引用附件先移入 `.mdnote/trash/`，用于撤销和崩溃恢复；
- 保留期结束后物理删除；
- 同步删除使用 attachment tombstone；
- 启动时从全部 `.note.json` 建立 `attachment UUID -> owner note UUID` 所有权索引；
- 一个 attachment UUID 被多个 sidecar 声明时创建冲突，不允许共享；
- 公共目录中没有所有者的附件移入 trash；
- 不扫描其他笔记的 Markdown 来判断附件是否仍被当前笔记引用。

## 7. 保存、Repository 与运行状态

数据流：

```text
SwiftUI
  -> LibraryRepository
      -> FileLibraryStore actor
      -> SyncStateStore
```

- `FileLibraryStore` 负责文件真源、路径校验、事务和恢复；
- `LibraryRepository` 向 SwiftUI 发布不可变快照；
- `SyncStateStore` 保存 checkpoint、待上传、冲突和重试状态。
- `LibraryRepository` 当前直接读取完整正文与附件快照，不实现全局搜索或按需正文加载。

保存顺序：

1. 编辑器更新内存正文并标记 dirty；
2. 防抖后把正文、sidecar 和附件写入同卷 staging；
3. journal 记录目标路径及新旧摘要；
4. 原子替换文件或重命名目录；
5. 提交 journal；
6. 更新同步状态；
7. 启动时完成或撤销未提交事务。

编辑会话状态为：

```text
clean -> dirty -> saving -> clean
                         -> failed
```

保存失败时保留内存内容并显示“尚未保存”。启动先恢复 journal，再读取并校验完整文件快照，
最后发布列表。

## 8. GitHub 同步

### 8.1 同步目标

- 只支持经过验证的私有仓库；
- 沿用应用专用分支 `mdnote-data-v1`；
- 应用拥有该分支的完整文件树；
- 不 force push；
- 仓库变为公开、归档、禁用或失去写权限时暂停同步；
- 恢复私有和写权限后重新验证再继续同步。

### 8.2 同步内容与协议

同步内容：

- `library.json`；
- `notebooks/` 下的正文和 sidecar；
- 公共 `.attachments/` 下的图片附件；
- GitHub 远端 `.mdnote-sync/state.json`。该文件合并 manifest、Git blob 映射、
  版本向量和 tombstone，不再单独保存 manifest、revision 或 tombstone 文件。

`.mdnote/` 不上传。大附件继续使用 Git LFS，并校验大小和 SHA-2a da fdsa s56afas。

同步协议保留：

- library、notebook、note 和 attachment UUID；
- 对象版本、摘要和更新时间；
- 本地持久化待上传队列；
- 远端 HEAD checkpoint；
- tombstone；
- Git commit HEAD 乐观并发；
- 双设备编辑、编辑/删除和笔记移动冲突；
- LFS、失败重试和配额错误；
- 首次上传或远端恢复方向确认。

一次同步批次生成一个原子 Git commit。同步失败不影响已经保存的本地文件。

### 8.3 不支持手工编辑

GitHub 文件树只用于同步、查看和下载：

- 不导入 GitHub 网页、Git CLI 或其他编辑器的手工修改；
- HEAD 或文件树未由有效 mdnote `state.json` 推进时暂停同步；
- 缺失 sidecar、手工 rename、重复 UUID 或被修改的协议文件不自动修复；
- UI 要求用户恢复应用生成的有效提交或更换仓库；
- mdnote 客户端之间的正常并发修改继续按同步协议处理。

## 9. 异常规则

- 非法 UUID basename：隔离并报告错误；
- basename 与 sidecar UUID 不一致：停止载入对应对象；
- 同一 UUID 存在多个正文：创建冲突记录；
- 正文存在但 sidecar 缺失：保留正文并报告错误；
- sidecar 存在但正文缺失：按内容缺失处理，不创建空正文；
- 附件缺失：保留 Markdown 引用并显示不可用；
- 附件 checksum 不一致：拒绝作为可信本地附件加载；
- 未知 `formatVersion`：只读报错，不写回；
- 符号链接或路径逃逸：拒绝载入；
- GitHub 仓库变为公开：暂停同步。
# asdfsfsad ff sfds ffdsa ssfa afsasfdsasa
## 10. 实施与验收
sass  fsfs  fasfds
实施顺序：

1. 定义 library、notebook、note、attachment 和 sync JSON codec；
2. 实现 UUID 路径校验、`FileLibraryStore` 和 journal；
3. 实现直接读取完整文件快照的 `LibraryRepository`；
4. 接入 Markdown、HTML、状态恢复和笔记链接；
5. 接入笔记专属附件的导入、预览、导出和删除；
6. 实现 GitHub 文件树 provider 和同步协议；
7. 删除业务模型对 SwiftData 正文、关系和二进制的依赖；
8. 完成故障、并发、性能和真实窗口 UI 验证。

验收必须覆盖：

- UUID 笔记本目录及 UUID 正文/sidecar 配对；
- 笔记本改名、笔记移动和 UUID 链接稳定性；
- Markdown、HTML、sidecar 和附件的原子保存与崩溃恢复；
- 连续输入、切换笔记、关闭窗口和保存失败；
- 图片类型、像素、100 MiB、checksum 和路径安全；
- 原始文件名只进入 sidecar，导出时安全恢复；
- 删除图片不扫描其他笔记正文，删除笔记按 sidecar 清理公共目录中的所属附件；
- 撤销可从保留期内 trash 恢复附件；
- GitHub 私有仓库、专用分支、HEAD 并发、断网重试和 LFS；
- 仓库变公开或发生手工修改后暂停同步；
- 两个 mdnote 客户端的编辑、删除、移动和附件冲突；
- UI 测试使用临时资料库，不访问用户真实容器和 GitHub。
