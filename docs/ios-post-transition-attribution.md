# 帖子详情 Zoom 转场参考

帖子详情返回/进入的缩放、位移、圆角遮罩和交互跟随参考 iNod（提交
`74f6e47049c293398f163c14a27047ef29ced533`）的
`NodeSeek/App/Navigation/PostNavigationAction.swift`、
`NodeSeek/App/Navigation/ForumNavigationStack.swift` 与
`NodeSeek/Features/Posts/Thread/ThreadBackButton.swift`：

- `matchedTransitionSource(id:in:)` 以帖子卡片为目标几何，并按卡片圆角裁切；
- `navigationTransition(.zoom(sourceID:in:))` 负责进入和返回的系统缩放转场；
- 返回按钮使用 UIKit 控件，优先于缩放转场的侧滑识别器处理点按。

Nodyssey 的导航路径由自有容器持有，不能改用 SwiftUI `NavigationStack` 路径；因此
`NativeOwnedNavigation.swift` 在自有容器中复现同一几何与手势语义，并保留
Nodyssey 的草稿/路由提交校验、tab 栏预览（024）和主页末尾恢复（022）。界面、
路由和数据仍由 Nodyssey 原生实现。

MIT License

Copyright (c) 2026 chentyke

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
