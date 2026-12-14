# 搜索刷新与失败基线（B）

起点 ce2281e6。未改版本、导航用例或首页凭据判断。

## 搜索

旧的非首页分支会新建 Pager，传 page=1 和 forceInitialRefresh。旧 search.feed 忽略二者。JVM 真实 Room/Paging、替代远端与行映射：新鲜缓存重开额外请求 0，NotLoading、remoteRefreshComplete=false、refreshReceiptVersion=null。Mac Swift 测试向原 ContentFeedTopRefreshFlight 回放无凭据的 Loading → NotLoading，仍 pending，测试用 200 ms watchdog 返回 false。两段独立执行，不是端到端手势。

仅改为等待 Loading 不可靠：快速响应时合并流可只交付 NotLoading；另有远端返回 50 行、窗口仍为 1 行的复测。iOS 搜索因此显式选择既有事务串行化与展示凭据 Pager，保留私有边界和查询清理，普通 searchFeed 不变。保留句柄的 pull 走 paging.refresh，等 ACK 和当次 refreshReceipt，失败核对 refreshFailure；旧实现仍按新 Loading 周期完成。搜索 Error 只提供活 Pager 的 paging.retry。板块仍强制换到第一页，只有首页回顶抑制行提示。

- Mac Swift：Content 90、Preview 29、Foundation 含 Recovery 112 全过。快速 A→B→A、Tab 离开/返回、迟到回调是生产 Store + 回调夹具，不是触摸自动化。
- `python3 iosapp/tests/feed_initial_refresh_test.py`：同一编译产物独立数据库 8 次，7 次通过，1 次在原 ordinaryWindow 阶段 5 秒超时，未进入新增测试。ce2281e6 原产物同样 7/8，未改原断言。另用真实 PrivatePostRepository 与单账号边界冷启动独立探针 8/8。每轮相同、变化、可翻页、访问后追加、失败、重试、空、再次空，请求页序 [1,1,1,2,1,1,1,1]。夹具用 100 行隔开本地 50 行窗口和远端边界；短页可能自动预取第 2 页，不能算第二次 REFRESH。
- `python3 iosapp/tests/board_retained_refresh_test.py receipts`：15 次远端调用，problems 为空。Xcode 27.2 Debug 模拟器 App 构建通过。未验证 iOS 26 运行或真实站点。

## 同环境基线

Mac mini，iPhone Duo，iOS 27.2 (24B91016s)，分别使用隔离设备。build76 从 ios-v1.2.33-build76（89cf3f5e）重建；build92 对照取 A 批原始 XML 和 xcresult。两次 bootstatus 都记录 Data Migration Failed，均能启动并运行 XCTest。

| 检查 | build76 | build92 |
| --- | --- | --- |
| 原始导航 | 0/3 | 0/3 |
| Kotlin iosSimulatorArm64Test | 75/76 | 75/76 |
| App 宿主 SVG | 1/1 | 1/1 |

两项失败均早于 A。三个导航用例均在 NativeNavigationUITests.swift:20 等待引导或首页可交互超时，尚未验证实际切页。建议独立导航测试批对照启动截图和 AX 树，区分启动遮挡、迁移与 Duo 可访问性暴露。独立 WebKit 测试在 6001/6703 ms 完成 WebView 初始化，6016/6718 ms 提交导航，8002/8010 ms 捕获超时；主队列和运行循环均有活动。建议独立 SVG 宿主批对比冷启动与导航回调，不以延长超时或放宽像素断言替代验证。普通 Room 冷窗口偶发超时另立分页稳定性批，追踪初次查询与失效交接。
