# Nodyssey · iOS

[进入 iOS 开发分支 → feat/ios-interactive-preview](https://github.com/StevenLi-codex/nodyssey/tree/feat/ios-interactive-preview)

Nodyssey 是非官方 NodeSeek 客户端。本仓库由 StevenLi-codex 基于 [5151561/nodyssey](https://github.com/5151561/nodyssey) 继续开发，保留上游 Android 客户端，使用 SwiftUI 开发 iOS 原生界面，复用 Kotlin Multiplatform 共享逻辑。`main` 是仓库首页，iOS 最新源码请看上方开发分支。

## 当前进展

- **开发中**。截至 2026 年 12 月，最新交付为 **1.2.33 build76**（`89cf3f5`）。这是未签名 IPA，需自行签名后安装。构建环境为 Xcode 27.2，该历史包支持 iOS 16+。当前开发分支最低要求为 **iOS 26+**。
- **如何辨认最新包**：11 月曾使用 1.2.34 build76–91，版本号比 12 月的包高。请按[版本与校验记录](docs/VERSIONING.md)核对原包 SHA-256，不要只看编号。
- **精简进度**：以保留功能为前提，计划将生产 Swift 从 16,348 行减至约 8,174 行。build76 为 15,431 行，已减少 917 行（5.61%），尚未达到减半目标。统计采用 pygount 的 Code 列，范围为 `iosapp/Nodyssey` 与 `iosapp/NativeCore/Sources` 下的 116 个 Swift 文件，不含测试。

反馈 iOS 问题时，请在本仓库注明版本、构建号、系统版本与复现步骤。

## 致谢与许可

原作者与上游项目：5151561/nodyssey。感谢 tyrad/nodeseek 和 mrzhiin/seekmate 提供的站点结构与接口参考。本项目与 NodeSeek 官方无关，沿用 [GPL-3.0](LICENSE) 许可。
