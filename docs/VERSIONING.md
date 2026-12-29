# iOS 版本与交付记录

**1.2.56 build113 已归档，未签名**（2026-12-29，iOS 26+）。下一可用编号为 1.2.57 build114。

## 2026-12-29 · 1.2.56 build113 已归档，未签名

- 构建提交 `03179736b020eaea192ba729bea1e7288c63b23d`，annotated tag `ios-v1.2.56-build113` 指向该提交。Mac Xcode 27.3 Release `-O`，`** ARCHIVE SUCCEEDED **`。归档前后 1,595 个文件校验一致，115 个 App Swift 文件实际编译。分支 `feat/ui10-fix-20261229`。
- `Nodyssey-1.2.56-build113-unsigned.ipa`，24,237,239 字节，arm64 iPhoneOS 26.0+，安装前需签名。SHA-256 `1cce6e60f12180d3449b1dda5754a2dc00eda29789873f750c964d79f7084bcc`。包内 `LICENSE`（GPL）与 `iNod-MIT.txt` 与仓库源文件逐字节一致。
- UI-10 四批修复：补齐缺失入口、轻量减法与行热区、首载布局占位稳定、导航/分享/图库/转账快捷路径；另修正 Sharing 测试目标 macOS 13 上 `ContentShareLink` 的 `onChange` 签名兼容问题。Swift 套件：Foundation 119、Editor 66、ContentUI 123（94+29）、AccountUI 61、Library 35、Media 19、Sharing 16、Rendering 21、Image 19、SettingsUI 34+102 checks，全部通过。预存失败保持：nav UITest 0/3、Kotlin SVG 75/76、CONTENT_COMPOSITION=1。未做真机、真实账号、真实支付/上传验收；导航交互级验收待 Steven 真机。
- 编号说明：`feat/ios-interactive-preview` 原工作树的未提交视觉实验也曾标 build113，但未提交、未推送，不计占用；本编号按台账分配给本次归档，后续合并需另取新号。

## 2026-12-17 · 1.2.55 build112 已归档，未签名

- 构建提交 `7617bd8b9df5400df9bd0466b50c2815595e5ccd`，annotated tag `ios-v1.2.55-build112` 指向该提交。Mac Xcode 27.3 Release `-O`，`** ARCHIVE SUCCEEDED **`。归档前后 1,587 文件一致，113 个 App Swift 文件实际编译。
- `Nodyssey-1.2.55-build112-unsigned.ipa`，24,107,488 字节，arm64 iPhoneOS 26.0+，安装前需签名。SHA-256 `fbecca9c574ad19276f95a0089c636dfeda8877144b06275915826381f5a1a13`。
- 帖子转场用单调曲线消除过冲，详情层随进度渐隐至原卡片。Swift 118 项、脚本 44 项通过。iOS 27.2 模拟器提取生产 UIKit 转场，测试卡片进入、返回及程序驱动侧滑提交交接 RGBA 一致；尾段显示时间戳间隔 16.667 ms，实测回调最大 33.250 ms。另验 024、022 和隔离透明度的 75 帧等比字形。非整页或真机验收。

## 2026-12-17 · 1.2.54 build111 已归档，未签名

- 构建提交 `175ad71dbf69af7adcb7f8cb4e0b4159e5d1727d`，annotated tag `ios-v1.2.54-build111` 指向该提交。Mac 本地 Xcode 27.3 Release `-O`，`** ARCHIVE SUCCEEDED **`。归档前后 1,587 文件一致，113 个 App Swift 文件实际编译。
- `Nodyssey-1.2.54-build111-unsigned.ipa`，24,107,662 字节，arm64 iPhoneOS 26.0+，安装前需签名。SHA-256 `3def062cfac1abfd6e6e1db29e98278c80920e553b09fa800e05bda9d962bcd7`。
- 帖子详情改为等比缩放、独立圆角窗口裁切。Swift 117 项、脚本 44 项通过。iOS 27.2 模拟器提取生产转场代码，测试文字原生分辨率 76 帧横纵缩放完全一致，字形边界误差各轴不超过 2 px；另验 024 栏透明度及取消、022 末尾偏移恢复。程序驱动，非整机触摸验收。

## 2026-12-15 · 1.2.53 build110 已归档，未签名

- 构建提交 `eee1ded4994f074f8218aa94726edc49f72add75`，annotated tag `ios-v1.2.53-build110`（tag 解引用指向实际构建提交）。Mac 本地 Xcode 27.2 Release `-O`，无 Actions run；归档前后 1,587 个文件校验一致，113 个 Swift 源码均有实际编译记录，`** ARCHIVE SUCCEEDED **`。
- `Nodyssey-1.2.53-build110-unsigned.ipa`，24,105,172 字节，arm64 iPhoneOS，最低 26.0，未签名，安装前需签名。
- SHA-256 `aa21987ab718161779c26698e679235bd037937caf71b6afd21c1352112ec0d8`。
- 帖子详情进入/点返回/侧滑返回/取消侧滑使用参考 iNod（MIT，© 2026 chentyke）的 Zoom 几何：0.40 s spring（阻尼 0.86）、回弹 0.34 s、0.26 easeOut 仅保留给其他路由；详情表面按卡片位置缩放位移并裁切圆角遮罩，手势进度与 tab 栏透明度同步（024 延续），返回主页末尾偏移恢复保持（022）。主题：LibraryCollections 下载按钮改用主题强调色；离线 UI 验收覆盖明暗/系统深色/6 预设/自定义/已存主题/单色/墨水屏/重启保持。测试：NativeFoundation 116/116、test_tab_theme 5/5、iOS 27.2 Duo 离线 UI testReturnAnimation / testThemeUI / testThemeSystemDark 均通过。模拟器仅 iPhone Duo 侧栏；未真机、未真实账号写入。
- 台账更正：`ios-v1.2.52-build109` 解引用指向文档提交 `94349a940a7c492890c26ffb59bb6f2501e817b4` 而非构建提交 `12f4f71e6a49470b3a2020b956c3b4af5fa0dc78`；按禁止 force push 与不移动 tag 约束保持原 tag 未动，仅在此注明。

## 2026-12-15 · 1.2.52 build109 已归档，未签名

- 构建提交 `12f4f71e6a49470b3a2020b956c3b4af5fa0dc78`，annotated tag `ios-v1.2.52-build109`。Mac 本地 Xcode 27.2 Release `-O`，无 Actions run；归档前后 1,584 个文件校验一致，112 个 Swift 源码均有实际编译记录。
- 更正：该 tag 对象 `09bf70f52e8254efb97ea6b7ab182acfd3212a53` 解引用指向文档提交 `94349a940a7c492890c26ffb59bb6f2501e817b4`，不是实际构建提交 `12f4f71e6a49470b3a2020b956c3b4af5fa0dc78`。按禁止 force push 与不移动 tag 的约束，未改动/重建该 tag；本条仅作台账更正，后续编号不再引用此 tag 作为构建提交证据。
- `Nodyssey-1.2.52-build109-unsigned.ipa`，24,095,518 字节，arm64 iPhoneOS，最低 26.0，未签名，安装前需签名。
- SHA-256 `304e789c6b92b26cb683725c50c6c591fe4785283144bfb5789652b185717800`。
- 保留页统一延伸到底部安全区，帖子回复栏与付款核对浮层维持独立表面；单色风格对全部预设生效；选图取色改为用 CGContext 采样并写回十六进制草稿。Swift/脚本检查 42 项通过（新增 3 项先失败后通过）；iOS 27.2 Duo 底部 5 页滚动截图 1 个 XCTest 通过。iOS 27.2 iPhone Duo 仅提供侧栏限制，未验证竖屏底栏。主题逐项交互测试因离线 fixture 导航未完成，未取得完整运行时验收。1.2.49/106 与 1.2.50/107、1.2.51/108 均为归档前 Release 编译失败，未产出 IPA、未打 tag，编号不复用。

## 2026-12-15 · 1.2.51 build108 归档失败（编译）

- 1.2.51 / 108 的 Release 编译因取色代码局部变量 `data` 与照片数据重名失败；未生成 IPA、未创建 tag，编号不复用。

## 2026-12-15 · 1.2.50 build107 归档失败（编译）

- 1.2.50 / 107 的 Release 编译在 `UIImage.sampling`（该 SDK 无此方法）处失败；未生成 IPA、未创建 tag，编号不复用。改为用 `CGContext` 从选中的 CGImage 采样。

## 2026-12-15 · 1.2.49 build106 归档失败（编译）

- 归档前 1,584 个文件校验一致，Xcode 设置与 CI 覆盖值均为 1.2.49 / 106。
- Release 编译在 `SettingsThemeScreen.swift` 的选图取色处失败（`CGImage` 无 `sampling`）；未生成 IPA、未创建 tag，编号不复用。修复后使用 1.2.50 build107。

## 2026-12-15 · 1.2.48 build105 已归档，未签名

- 构建提交 `f3b68eb5bffc952ede362ea0ea10dacb1faaa751`，annotated tag `ios-v1.2.48-build105`。Mac 本地 Xcode 27.2 Release `-O`，无 Actions run。归档前后 1,583 个文件校验一致。
- `Nodyssey-1.2.48-build105-unsigned.ipa`，24,097,426 字节，arm64 iPhoneOS，最低 26.0，安装前需签名。
- SHA-256 `374a14d295e911cc8c6f352bf0e6eefb6c86c6a1b1288323a49ba4e101d14fee`。
- 六处搜索栏改用主页式浮动玻璃，图床密钥选择器独占一行。iOS 27.2 Duo 离线浅深色截图及主题帖拖动录屏验证。Swift 11 个入口通过，脚本 39/39。Kotlin/Native 75/76，WebKitSvgRasterizerTest 与 build99 同一失败，应用宿主像素测试通过。未测真机或真实账号写入。

## 2026-12-15 · 1.2.47 build104 已归档，未签名

- 构建提交 `8a2f1eacd9be4d4785f06d8f8b7c1ce2c62556c5`，annotated tag `ios-v1.2.47-build104`。Mac 本地 Xcode 27.2 Release `-O`，归档前后 1,582 个文件一致，无 Actions run。
- `Nodyssey-1.2.47-build104-unsigned.ipa`，24,100,045 字节，arm64 iPhoneOS，最低 26.0，安装前需签名。
- SHA-256 `3ce2d9c230c6b6bdf42a44a7ebf4381116e3047a652eacf347f1e29740122ae5`。
- 15 处 Form 迁移到共享卡片，去掉主题重复标题，修正文案、游客通知入口及星辰流水回退。Swift 11 个测试入口通过，脚本 37/37，iOS 27.2 Duo 离线 fixture 56 页浅深色及 10 页补拍通过。Kotlin/Native 75/76，WebKitSvgRasterizerTest 与 build99 同一失败，应用宿主 SVG 像素测试通过。图床 API 令牌的“保留已保存值”在 Duo 窄栏换行，和下方提示局部挤压；归档后复核确认，未替换原包，需下一编号修复。未测真机或真实账号写入。

## 2026-12-15 · 1.2.46 build103 已归档，未签名

- 构建提交 `00bf32da9ac612b727db08dfebe317828835c456`，annotated tag `ios-v1.2.46-build103`。Mac 本地 Xcode 27.2 Release `-O`，归档前后 1,582 个文件校验一致。
- `Nodyssey-1.2.46-build103-unsigned.ipa`，24,078,715 字节，arm64 iPhoneOS，最低 26.0，安装前需签名。
- SHA-256 `9ecea794c3b7fba057ffdd7893834ab5ab444cb50c392c4d2e8bacc573a25e89`。
- 个人页 18 个子页统一为卡片列表与胶囊筛选排序：移除页内开发说明与 Local/Remote 图例，筛选/排序收进右上角菜单/胶囊，评论行展示楼层、原帖标题与我的评论，空态/加载/错误复用统一组件；参考 iNod 布局并补充 MIT 署名。测试：NativeCore 26、NativeAccount 60、NativeContent 91+29、NativeEditor 66、NativeFoundation 111、NativeImage 19、NativeLibrary 35、NativeMedia 18、NativeRendering 21、NativeSettings 26+94、NativeSharing 16 全部通过；iOS 27.2 Duo 离线 fixture UI 测试 18 页浅色与 3 页深色通过，OCR 复核无开发说明文字。未测真机、真实账号写入及外站 Web 内容（providers/friends 为外部 Safari 页）。

## 2026-12-15 · 1.2.45 build102 已归档，未签名

- 构建提交 `107d1a33f106f641ab224bb5c3b8cae0b52c3cba`，annotated tag `ios-v1.2.45-build102`。Mac 本地 Xcode 27.2 Release `-O`，归档前后 1,581 个文件校验一致。
- `Nodyssey-1.2.45-build102-unsigned.ipa`，23,998,360 字节，arm64 iPhoneOS，最低 26.0，安装前需签名。
- SHA-256 `2bb8240cdb2621db57f6c0c57d5d2e412ebf42a3061f9520b7c9dd18472f7d7a`。
- 私信时间戳改用本地时间与日期分组，气泡统一主题色/中性色与左右对齐，输入栏复用玻璃胶囊并把 Markdown/格式收进 + 菜单，私信隐藏 tab 栏并支持转场；帖子详情首楼改为统一连续卡片。测试：NativeCore 26、NativeEditor 66、NativeFoundation 111、NativeContent 91+29；iOS 27.2 Duo 隔离登录态、离线传输 Debug `-O` 界面测试 4 项（长对话、键盘、浅/深色详情）通过。未测真机、真实账号及外站内容。

## 2026-12-15 · 1.2.44 build101 已归档，未签名

- 构建提交 `4ecda515c228e489375b245687cd521849c0480d`，annotated tag `ios-v1.2.44-build101`。Mac 本地 Xcode 27.2 Release `-O`，归档前后 1,579 个文件校验一致。
- `Nodyssey-1.2.44-build101-unsigned.ipa`，23,995,625 字节，arm64 iPhoneOS，最低 26.0，安装前需签名。
- SHA-256 `4c6f978aac4864f47f3dd81703526dd729fb50e2b67d896b4fa3bfbbbd1c96ff`。
- 刷新圆环改为无子控制器的视图，首屏等待设置，统一跨宿主主题色，移除主页重复个人入口。iOS 27.2 Duo 隔离登录态：旧版 18 项独立动作重放仅主题帖、评论复现相同层级异常；新版 XCUITest 宫格 18/18 可进可退，粉色主页、详情、个人页截图通过。未测真机、真实账号、外站内容及 Kotlin 测试。

## 2026-12-15 · 1.2.43 build100 已归档，未签名

- 构建提交 `dca8ae9786fbd8ff81897c9a0f51b4daab82d497`，annotated tag `ios-v1.2.43-build100`。Mac 本地 Xcode 27.2 Release `-O`，归档前后 1,579 个文件一致。
- `Nodyssey-1.2.43-build100-unsigned.ipa`，23,994,948 字节，arm64 iPhoneOS，最低 26.0，安装前需签名。
- SHA-256 `a9ad6ed5f4f80b1a0b58600edc6d989335faeb8add08018b52c082ac4da08d18`。
- 首页返回时原生栏跟随点返回、侧滑及取消渐变。Swift 491/491，Settings 94/94。iOS 27.2 Duo 限宽夹具：实测为侧栏，取消后隐藏，追加 60 pt 动态 inset 测试末尾恢复至 988 pt。未验证竖屏真机底栏，未重跑全量导航及 Kotlin 测试。

## 2026-12-14 · 1.2.42 build99 已归档，未签名

- 构建提交 `1524181ec805ec6e8368b9c5ab35d507ae29a35b`，annotated tag `ios-v1.2.42-build99`。Mac 本地 Xcode 27.2 Release `-O`，归档前后 1,579 个文件校验一致。
- `Nodyssey-1.2.42-build99-unsigned.ipa`，23,992,291 字节，arm64 iPhoneOS，最低 26.0，安装前需签名。
- SHA-256 `522055fac7294a4a6539a09b2b8ddb5d9e15e9e51a3f1c958577f65c7cd99300`。
- 统一帖子回复栏，优化板块切换收尾及主页列表末尾返回位置。Swift 491/491，Settings 94/94（含基础 26 项），Kotlin JVM 427/427。
- iOS 27.2 模拟器：Kotlin Native 75/76（独立 WebKit SVG 捕获 8,007 ms 超时），App 内 SVG 1/1，导航 0/3（两项等待首页选中、一项等待标签或引导入口）。失败用例与 build98 相同，未改断言。回复栏三态使用本地夹具，未做真机验收。

## 2026-12-14 · 1.2.41 build98 已归档，未签名

- 构建提交 `a679cc67aa780b42692b6b8eecf687855f30e253`，annotated tag `ios-v1.2.41-build98`。Mac 本地 Xcode 27.2 Release `-O`，归档前后 1,579 个文件校验一致。
- `Nodyssey-1.2.41-build98-unsigned.ipa`，23,977,132 字节，arm64 iPhoneOS，最低 26.0，安装前需签名。
- SHA-256 `41b04aefcdcb8441a2e3f3a4d9b09c5a10518d9674119ce47aa14bb302dce541`。
- 统一主按钮、间距、圆角、字体和玻璃背景。Swift 491/491，Settings 94/94（含基础 26 项），Kotlin JVM 427/427。
- iOS 27.2 模拟器：Kotlin Native 75/76（独立 WebKit SVG 捕获 8,017 ms 超时），App 内 SVG 1/1，导航 0/3（均等待首页标签或引导按钮超时，与既有基线一致）。未改断言，未做真机验收。

## 2026-12-14 · 1.2.40 build97 已归档，未签名

- 构建提交 `ada2474f2bf55236a73183ca1f2d2dbe4a4c7f9a`，annotated tag `ios-v1.2.40-build97`。Mac 本地 Xcode 27.2 Release `-O`，未使用 Actions。
- `Nodyssey-1.2.40-build97-unsigned.ipa`，23,978,102 字节，arm64 iPhoneOS，最低 26.0，安装前需签名。
- SHA-256 `eb979e6bfd0c0ed5667f8b19b1e66f7464ed78ac4d199547c4668eb98383b8d3`。
- 详情页底部只保留回复栏一处安全区预留（末条与回复栏间距 38 pt→15 pt），登录页改用共享玻璃面/圆角/间距并去掉重复关闭按钮；首页返回后校准系统 tab 栏。归档前后 1,579 个文件校验一致。
- 未做真机竖屏浮动 tab 返场验证；iOS 27.2 仅有 iPhone Duo（横屏）模拟器，未运行 Kotlin 共享层测试（本轮未改共享层）。

## 2026-12-14 · 1.2.40 build97 已预留

- 详情页底部改为单次安全区消费，回复栏上移 24 pt；首页返回校准系统 tab 栏；登录页统一玻璃面、圆角与间距。
- 计划在 Mac 本地执行 Release 归档。未做真机（竖屏浮动 tab）返场验证，仅 iPhone Duo 模拟器横屏回归。

## 2026-12-14 · 1.2.39 build96 已归档，未签名

- 构建提交 `11459d20a8cbae8a4649f8eafd9137d3f6a397a1`，annotated tag `ios-v1.2.39-build96`。Mac 本地 Xcode 27.2 Release `-O`，未使用 Actions。
- `Nodyssey-1.2.39-build96-unsigned.ipa`，23,968,131 字节，arm64 iPhoneOS，最低 26.0，安装前需签名。
- SHA-256 `b53278b4104e0e9b77862fde1b73ee306692d11f3476bbd74bd67474805b7ca9`。
- 首页滚动与板块切换动画修复 `633cc357`，候选验收通过。归档前后 1,578 个文件校验一致，未做真机安装验证。

## 2026-12-14 · 1.2.38 build95 已归档，未签名

- 构建提交 `aa4b70a2e84480848008bf8005388ddfcbcbd8f4`，annotated tag `ios-v1.2.38-build95`。Mac 本地 Xcode 27.2 Release `-O`，未使用 Actions。
- `Nodyssey-1.2.38-build95-unsigned.ipa`，23,965,088 字节，arm64 iPhoneOS，最低 26.0，安装前需签名。
- SHA-256 `3dabcf1d78bb096d3fd247f88f1fe9e27113eca21fc13f95674c8af3a90dec5e`。
- 修正首页登录跳转和匿名配置的错误分类。共享层 JVM 测试 348 项通过。未操作真实登录账号，真机响应及签到恢复情况待确认。

## 2026-12-14 · 1.2.37 build94 已归档，未签名

- 构建提交 `b465fd692bdbe492cab2fcee72173261e4c7e0b0`，annotated tag `ios-v1.2.37-build94`。Mac 本地 Xcode 27.2 Release `-O`，未使用 Actions。
- `Nodyssey-1.2.37-build94-unsigned.ipa`，23,963,547 字节，arm64 iPhoneOS，最低 26.0，安装前需签名。
- SHA-256 `02cc292be662b826de44590ede2f67cadbae51d2df55c8ae602b084ea0485ac0`。
- iOS 27.2 模拟器固定 300 行，每组预热后 12 次。滚动帧间隔中位/P95 从 50.00/50.04 ms 降至 16.67/24.53 ms。板块切换动画帧间隔基本持平，主线程 CPU 中位从 123.72 降至 77.40 ms。独立触摸测试 6 次横滑均切板块，无误入帖，点按和长按预览各通过一次。
- Account、Content、Foundation 共 200 项通过。个人页区分错误类别，修正签到失败仍显示检查中。未操作登录账号，实际账号响应和 iOS 26 真机表现待确认。未重跑 build93 全部回归。

## 2026-12-14 · 1.2.36 build93 已归档，未签名

- 构建提交 `9f7157e4538883e121826c36b1a3a3046abf2e88`，annotated tag `ios-v1.2.36-build93`。Mac 本地 Xcode 27.2 Release `-O` 归档，未使用 Actions。
- 原包 `Nodyssey-1.2.36-build93-unsigned.ipa`，23,968,268 字节。安装前需自行签名。
- SHA-256 `beb383cecd875daeec19772aaeb3fcec078d991df173fd857f06a6cfd395a16e`。
- `Info.plist` 为 1.2.36 / 93，MinimumOSVersion 26.0。Mach-O 为 arm64、iPhoneOS、minos 26.0。
- iOS 27.2 模拟器上 Kotlin iosTest 75/76，独立 WebKit SVG 捕获在 8,009 ms 超时。App 内 SVG 1/1，导航 UITest 0/3，引导及首页标签识别超时。未在 iOS 26 运行验证。
- 独立冒烟中，访客搜索 `vps` 两次均显示“操作未能完成”，重试和下拉后仍未取得结果。搜索结果页刷新未验收，原因待查。

## 历史核对

| 时间 | 版本与构建号 | 依据 |
| --- | --- | --- |
| 2026-11-20 | 1.2.33 build75 | 构建分支 `6940c94` |
| 2026-11-21 至 22 | 1.2.34 build76–91 | Git 构建分支及 Actions 工作流覆盖值；76、77 分别指向 `8ad25e2`、`e8b640c`。包括失败或取消的编号，不代表每个编号都有交付包。 |
| 2026-11-22 | 1.2.34 build91 | [Actions 45006419617](https://github.com/StevenLi-codex/nodyssey/actions/runs/45006419617) 成功，源码 `717785b`。历史交接记录中的未签名 IPA 为 21,088,510 字节，SHA-256 `60186130e0f0481328e86e38f7fec236979ffca2d554aef10d6b0168e5efa098`。 |
| 2026-12 | 1.2.33 build76 | 当时交付，回退并复用了 76；原包实测见下。仅补记，不重编号。 |

## 2026-12-13：1.2.35 build92 已归档，未签名

- 源码：`9e800d3da14f416e73190e39b8c1d727e37944c1`，annotated tag：`ios-v1.2.35-build92`。Mac 本地 Release 归档，未使用 Actions。
- 原包：`Nodyssey-1.2.35-build92-unsigned.ipa`，23,954,303 字节。安装前需自行签名。
- SHA-256：`a16d039b9938e414112140d1868eb96e3afdcc1a622b2125e547ca1865a8a9f2`。
- `Info.plist`：1.2.35 / 92，MinimumOSVersion 26.0；Mach-O：arm64、iPhoneOS、minos 26.0。
- iOS 27.2 模拟器：Kotlin iosTest 75/76（独立 WebKit SVG 捕获超时），App 内 SVG 1/1，导航 UITest 0/3（引导或首页标签识别超时）。未在 iOS 26 运行验证，不能视为全量验收通过。

## 历史交付：2026-12（build76）

- 文件：`Nodyssey-1.2.33-build76-unsigned.ipa`，23,965,750 字节，未签名，安装前需自行签名。
- 源码：`89cf3f5eb9d1680e6f7ea9c36bc1bfe456f4acf8`，annotated tag：`ios-v1.2.33-build76`。
- 原包 SHA-256：`35580fe16f3775f20894984c8e7dbb67018dba2cd2677b904b1c66e82c338b3f`。

## 编号与交付规则

1. 所有 iOS 分支、本地归档和 CI 共用一份编号台账，以 `main` 上本文为准。归档前核对台账、Git 历史、标签、工作流覆盖值及既有产物。按整数三元组比较营销版本，按整数比较构建号；两者都必须严格大于各自历史最高值。通常补丁号和构建号各加一，跨大版本也不重置构建号。
2. 先在台账登记版本、构建号、日期和“已预留”，同步开发分支后再归档。串行分配；并发冲突须刷新台账重新取号。失败、取消、撤回和重打均保留记录，不复用编号。原包按相同摘要重新分发不算重打。
3. 构建前核对 Xcode 的 `MARKETING_VERSION`、`CURRENT_PROJECT_VERSION` 和 CI 命令行覆盖值。工程与 `ios-swiftui.yml` 均须与预留编号一致，否则不得启动归档。构建后核对 IPA 内 `Info.plist` 的 `CFBundleShortVersionString` 与 `CFBundleVersion`，不一致则停止交付。
4. 文件名为 `Nodyssey-X.Y.Z-buildN-unsigned.ipa`。对未签名原包执行 `shasum -a 256 文件名`，在台账追加日期、状态、版本、构建号、源码完整 SHA、tag、文件名、字节数、SHA-256、签名状态及适用的 Actions run。接收方在签名前复算；摘要不符不得安装。签名后的文件另记摘要，不能覆盖原包记录。
5. 在实际构建的源码提交上创建 annotated tag `ios-vX.Y.Z-buildN`，注释写明版本、构建号、IPA SHA-256 和签名状态。推送后核验标签对象及目标提交；禁止移动或覆盖标签。更新两分支的交付记录和下一编号。标签不等于 GitHub Release。
