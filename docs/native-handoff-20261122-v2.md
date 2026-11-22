# Nodyssey iOS 原生客户端 · 交接文档 v2

更新：2026-11-22（上海）
上一版：`docs/native-handoff-20261122.md`（v1，本文件取代其状态部分）

---

## 1. 当前状态一览

| 项 | 值 |
|---|---|
| 工作树 | `/home/hermes/projects/nodyssey-ios-interactive-preview` |
| 分支 | `feat/ios-interactive-preview`（构建走 `build/ios-1.2.34-<N>-<date>`） |
| HEAD | `717785b` |
| 最新包 | build 91，run `45006419617`，已核验 |
| 远端 | `StevenLi-codex/nodyssey` |

**build 91**：`Nodyssey-1.2.34-build91-unsigned.ipa`，21,088,510 bytes，
SHA-256 `60186130e0f0481328e86e38f7fec236979ffca2d554aef10d6b0168e5efa098`，
bundle `io.github.nodyssey`，arm64，minOS 16.0，未签名。

该包 = Mac 工作树 patch 的四项 + 私聊与图床设置页的 Figma 对照第一轮。**未做真机验收。**

---

## 2. 本轮接手的 patch

来源：Mac 工作树 `codex/ios-native-handoff`，基线 `ebd8d76d`（build 87），
文件 `native-handoff-20261122-worktree.patch`，已 `git apply --check` 后应用，commit `a6e7123`。

其中包含：

1. **图床**：服务商选择改为 sheet、图库由真实 listing 驱动（测试中/成功/失败+重试）、删除确认显示图片名、删除完成提示。
2. **首页板块横滑**：相邻板块真实列表预载，按 viewport 宽度换算 progress，整页落位；只有当前列表接收手势与记录位置。
3. **正文返回手势**：`ContentBackSwipe.hasHorizontalContent` 取代宽度+inset 比较。
4. **私聊**：附件左、发送右，原生附件面板复用照片与图床入口。

### 关于 v1 文档里那条"修复"的重要更正

v1 记录的

```
contentSize.width > bounds.width - left - right + 1
```

与原始 `contentSize.width + left + right > bounds.width + 1` **代数等价**，等于没修。
真正的判定必须只拦「分页 / 横向 bounce / 可缩放 / 真正横向溢出」，见 `ContentBackSwipe.hasHorizontalContent`。

---

## 3. 用户实测发现的根因（保留，勿重复踩）

1. **正文返回手势失效、标题栏可滑**：列表被误判为横向滚动区（见 §2 更正）。
2. **单板块下拉是假刷新**：`paging.refresh` 只重读已持有 pager；已改为 `feed` + `forceInitialRefresh` + 新 pagerId（Kotlin `NativeContent.kt:336` 对任意 slug 均支持）。
3. **导航栏灰方框**：iOS 26 上 `toolbarBackground(.hidden)` 不再清玻璃底；改用 `toolbarBackgroundVisibility(.hidden, for: .navigationBar)`（`nativeClearNavigationBar()`，旧系统回落）。
4. **TabView pager 抢不到横滑**：页内 List 的 pan 先接管横向拖拽。该方案已弃用，改用按 viewport 宽度位移的相邻页容器。

---

## 4. Figma 接入（本轮新增能力）

- 文件 key：`RDTgmT2XPZWmgiNURNlxo2`
- Token：`/home/hermes/.secrets/figma.token`（600，**勿回显、勿入 git**）。该 token 曾出现在聊天记录里，**建议轮换**。
- 导出目录：`/home/hermes/.hermes/cache/figma-export/`

| 画板 | node id | 文件 |
|---|---|---|
| ① 图床设置 | 2:23 | 01-host-settings.png |
| ② 服务商选择 | 2:38 | 02-provider-picker.png |
| ③ 自定义配置 | 2:53 | 03-custom-config.png |
| ④ 测试中 | 2:68 | 04-testing.png |
| ⑤ 已上传图片 | 2:83 | 05-gallery.png |
| ⑥ 连接失败 | 2:98 | 06-failed.png |
| ⑦ 删除确认 | 2:113 | 07-delete-confirm.png |
| ⑧ 删除完成 | 2:128 | 08-deleted.png |
| 私聊普通态 | 4:353 | m1-normal.png |
| 私聊输入态 | 4:437 | m2-input.png |
| 私聊附件面板 | 4:563 | m3-attachments.png |

取值方式（不要靠肉眼估）：

```
GET https://api.figma.com/v1/files/<key>/nodes?ids=2:83&depth=3   # 尺寸/间距/颜色/字号
GET https://api.figma.com/v1/images/<key>?ids=...&format=png&scale=2
```

### 画板 ① 已落地与仍缺

已落地：保存/测试连接/断开连接竖排（主按钮实心、测试中性、断开红字），"保存后才可测试"进 footer。

仍缺：`NODYSSEY / 图片服务` 上下文行、字段"标签在上/值在下"布局（当前用 `TextField` 单行）、`#F2F2F7` 分组底色与 12pt 卡片圆角需按节点值核对。

### 私聊已对齐（来自 m1 实测）

`#F2F2F8` 会话背景、白色对方气泡、`#E4ECFF` 自己富文本、13/8/6 内边距、
28pt 头像 + 8pt 间距、组内 4pt / 跨组 12pt、70% 最大宽度、10pt 时间、12pt semibold 日期胶囊。

---

## 5. 未完成 / 下一轮

1. 图库（⑤）、删除确认（⑦⑧）、服务商选择（②）、自定义配置（③）逐项对图。
2. 私聊输入态（m2）、附件面板（m3）核对：输入栏高度、工具栏顺序、附件面板分组。
3. 真机回归清单（**全部未验**）：
   - 正文中段横滑返回、回复区长按后返回、略斜起手；
   - 主页板块横滑首帧/反向/快速连滑/落位、相邻板块加载慢；
   - 图床测试失败→重试→删除确认→删除完成；
   - 私聊三态布局与发送状态。
4. Home 保位租约：多页挂载时 `matches.count == 1` 不满足会 fail closed（不跳位，也不再介入）。

---

## 6. 出包流程（每次照做）

1. 改 `.github/workflows/ios-swiftui.yml` 的 `CURRENT_PROJECT_VERSION` 与 IPA 名。
2. push 到 `build/ios-1.2.34-<N>-<date>`，`workflow_dispatch`，inputs `archive=true, archive_only=true`。
3. 下载：`scratch/build78/download78.py <run_id>`；核验：`scratch/build78/verify_ipa.py artifact78/<ipa>`。
4. 核对 run 的 head SHA 与本地提交一致后才发包。
5. 只有核验过的包才能用 MEDIA 发送。

最近几次 run：88 成功、89 失败、90 失败、91 成功。失败原因分别是
`colorScheme` 未在该视图声明、`Section(title){}footer:{}` 非法重载。

---

## 7. 编译前自查（本轮踩过的坑）

- SwiftUI `Section` 带标题 + footer 必须写 `Section { } header: { } footer: { }`。
- 在子视图里用 `@Environment(\.colorScheme)` 前先确认该 struct 自己声明了它。
- 只在 Linux 上有 tree-sitter 语法检查，**没有 Swift 工具链**；语法通过 ≠ 类型正确，一次真实编译仍是唯一证据。
- Mac 通道已不可用（`nodyssey-mac-light-20261120/mac_light.py` 被 scratch 24h 清理删除），
  因此无法本地模拟器截图或跑 SwiftPM 测试；当前证据只有 CI 编译 + 用户真机反馈。

---

## 8. 关键文件

| 文件 | 作用 |
|---|---|
| `Content/ContentFeed.swift` | 主页 rail、相邻页容器（`boardPages`/`boardPage`）、刷新、跳页 |
| `Content/ContentPostPreviewState.swift` | 板块滑动 trace（`pageWidth` 换算 progress） |
| `Content/ContentBackSwipe.swift` | `hasHorizontalContent` + 起手/松手判定 |
| `Foundation/NativeOwnedNavigation.swift` | 返回手势准入、pop settle、Home 保位 |
| `Foundation/NativePageCanvas.swift` | 页面画布、`nativeClearNavigationBar()` |
| `Editing/EditorMessageThread.swift` | 私聊气泡与 `ChatPalette` |
| `Editing/NativeEditorScreens.swift` | 私聊输入栏（附件左/发送右） |
| `Media/NativeMediaScreens.swift` | 图床设置、服务商选择、图库与删除 |
| `.github/workflows/ios-swiftui.yml` | 归档构建入口 |
