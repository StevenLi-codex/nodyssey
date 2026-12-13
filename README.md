# Nodyssey · iOS

[进入 iOS 开发分支 → feat/ios-interactive-preview](https://github.com/StevenLi-codex/nodyssey/tree/feat/ios-interactive-preview)

Nodyssey 是非官方 NodeSeek 客户端。本仓库由 StevenLi-codex 基于 [5151561/nodyssey](https://github.com/5151561/nodyssey) 继续开发，保留上游 Android 客户端，使用 SwiftUI 开发 iOS 原生界面，复用 Kotlin Multiplatform 共享逻辑。`main` 是仓库首页，iOS 最新源码请看上方开发分支。

## 当前进展

- **最低系统 iOS 26+**。2026-12-14 已归档 **1.2.36 build93**（`9f7157e4`，Xcode 27.2，Release `-O`）。未签名，需自行签名后安装。
- **验收未全通过**　iOS 27.2 模拟器上，访客搜索重试后仍未取得结果，导航 UITest 未通过。独立 Kotlin WebKit SVG 测试超时，App 内 SVG 测试通过。尚未在 iOS 26 运行验证。详见[版本与校验记录](docs/VERSIONING.md)。
- **精简进度**　生产 Swift 从 16,348 行减至 15,430 行，累计减少 918 行（5.62%）。A–J 批次从 15,431 行减至 15,430 行，净减 1 行，尚未达到约 8,174 行的目标。统计采用 pygount 的 Code 列，范围为 `iosapp/Nodyssey` 与 `iosapp/NativeCore/Sources` 下的 117 个 Swift 文件，不含测试。

反馈 iOS 问题时，请在本仓库注明版本、构建号、系统版本与复现步骤。

## 致谢与许可

原作者与上游项目：5151561/nodyssey。感谢 tyrad/nodeseek 和 mrzhiin/seekmate 提供的站点结构与接口参考。本项目与 NodeSeek 官方无关，沿用 [GPL-3.0](LICENSE) 许可。
