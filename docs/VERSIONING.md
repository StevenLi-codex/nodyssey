# iOS 版本与交付记录

**1.2.36 build93 已预留 → 已归档（回归未全通过）**（2026-12-14，iOS 26+）。下一可用编号为 1.2.37 build94。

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
