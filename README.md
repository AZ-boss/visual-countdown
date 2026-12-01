# 可视倒计时 · Visual Countdown

![可视倒计时 Mac App 外观示意](assets/preview.svg)

离线、无广告的原生 SwiftUI 可视化倒计时。固定60分钟表盘，白色背景与红色扇面为默认配色，顺时针0 / 15 / 30 / 45，每分钟刻度、每5分钟数字，支持1–60分钟设置。

## 主屏幕网页版（无需续签）

[打开网页版](https://az-boss.github.io/visual-countdown/)

网页版保留可交互表盘、1–60分钟设置、背景/扇面配色、横竖屏布局与只显示表盘的暗背景专注模式。静态页面无第三方依赖、登录或分析脚本，计时和配色保存在本机浏览器中。

在iPhone/iPad上：

1. 用Safari打开上面的网页地址，等待页面下方出现“离线已就绪”。
2. 分享 → 添加到主屏幕；如有“作为网页App打开”，保持开启。
3. 第一次从主屏幕图标打开时也保持联网，确认“离线已就绪”，之后可离线使用，不需要Apple开发签名或每周续签。

原生App里的个人设置不会自动转移到网页，需要在网页里重新设一次。浏览器或系统清理站点数据后，离线缓存和设置可能丢失，需要联网重新缓存。网页在锁屏和后台时可能暂停，不能依赖准时提醒；返回时按保存的结束时间校准。保持亮屏取决于系统对Screen Wake Lock的支持和设备状态。

网页文件位于 `docs/`，可用任意HTTPS静态网站托管。GitHub Pages的发布来源为 `main` 分支的 `/docs`。本地预览可运行：

```sh
python3 -m http.server 8000 --directory docs
```

浏览器访问 `http://localhost:8000/`。已检查竖屏/横屏、改色、分钟输入、暂停继续、专注切换；停止预览服务后重新打开，页面、配色及暂停状态仍保留，并能离线继续计时。iPhone主屏幕安装需在设备上完成。

## Mac 功能

- 菜单栏迷你图标，点击弹出时间设置与开始、暂停、继续、重置。
- 可缩放完整窗口，点击或拖动表盘选时间。
- 置顶圆形悬浮表盘：默认148×148点，最小96×96点，圆盘外四角透明；计时开始时可自动收成悬浮小窗。
- 鼠标移入悬浮表盘显示暂停/继续、展开及收起按钮。
- 背景和倒计时扇面分别改色，提供常用色与自定义颜色选择，自动保存；深色区域使用浅色刻度。
- 前台计时时保持屏幕亮着，暂停、重置和结束后释放休眠限制。主动锁屏、合盖等系统行为仍有效。

完整窗口与菜单栏共用同一个计时状态。时间、配色保存在本机，无需登录或联网。

## iPhone / iPad 功能

- 竖屏设置页：表盘靠上，时间、开始/暂停/继续、重置及配色入口按层次排列。
- 横屏自适应布局，点按或拖动表盘选择1–60分钟，也可输入数字。
- “表盘颜色”分别修改背景与扇面，支持常用色、自定义颜色和恢复默认。
- 开始后自动放大并居中表盘，周围变暗，进入只显示表盘的专注模式。
- 轻点专注表盘可呼出操作；暂停、重置返回设置界面。
- 简洁的白底红色扇面App图标；时间与配色自动保存在设备本地。

此处公开的是源码，不包含任何个人签名的手机安装包。已有Mac v1.0.0下载包保持原版本；本次手机功能更新位于主分支源码中。

## 平台与进度

| 平台 | 最低版本 | 状态 |
| --- | --- | --- |
| macOS | 14 | 主要开发和试用平台，Apple Silicon本地版 |
| iPhone / iPad | iOS / iPadOS 17 | 配色、横竖屏布局与专注模式；iPhone已完成真机安装试用和模拟器交互检查，iPad真机待验证 |
| Apple Watch | watchOS 10 | 原生目标、Digital Crown分钟设置、结束振动代码；最新watchOS模拟器构建通过，真机待验证 |

Mac 的置顶悬浮窗与菜单栏操作属于 macOS 功能。iPhone / iPad 有独立的配色面板与全屏专注显示。Apple Watch 真机功能仍待验证。

## 构建

使用支持目标系统的完整 Xcode，打开 `VisualCountdown.xcodeproj`，选择 Scheme：

- `VisualCountdownMac`：Mac
- `VisualCountdownMobile`：iPhone / iPad
- `VisualCountdown`：Apple Watch

Mac 开发构建不需要付费开发者会员。项目没有第三方依赖。建议使用当前稳定版Xcode，并安装需要的iOS/watchOS平台组件。

```sh
xcodebuild -project VisualCountdown.xcodeproj -scheme VisualCountdownMac \
  -configuration Release -destination 'platform=macOS' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
```

构建结果在 `build/Build/Products/Release/VisualCountdownMac.app`。本地使用可自行进行临时签名：

```sh
codesign --force --deep --sign - build/Build/Products/Release/VisualCountdownMac.app
```

本地临时签名不等于Apple公证。其他Mac上的下载版可能被Gatekeeper拦截；请优先从源码构建，并在确认来源后按系统指引处理，不需要关闭系统安全保护。

iPhone、iPad及Apple Watch真机安装需要在Xcode选择自己的签名团队与独有Bundle Identifier。免费Personal Team的签名通常7天到期，需重新安装；App日常离线计时不需要联网。这里没有TestFlight/App Store发行版本。

## 使用

1. 打开App，在屏幕顶部右侧找到小圆形倒计时图标。
2. 输入1–60分钟并点“设定”，再点“开始”。暂停或计时中如需重新设时间，先重置。
3. “打开完整窗口…”可显示大表盘；点击或拖动表盘选择分钟。顶部0的接缝对应60分钟。
4. “悬浮小表盘”或完整窗口中的“悬浮小窗”切换置顶圆盘；“收起到菜单栏”隐藏窗口，计时继续。
5. 展开“表盘颜色”分别修改背景和扇面。可一键恢复白底红色。

首次运行会打开完整窗口；后续启动可能只显示菜单栏图标。关闭窗口不会退出App；请使用菜单中的“退出”。

## 提醒与系统限制

- **Mac本地测试版后台提醒仍存在通知授权错误**，不能依赖后台到期声音或通知；界面会提示错误，计时和操作不被阻塞。该问题尚未解决。
- Apple Watch不能由普通App无限期强制亮屏；常亮显示取决于机型、系统、用户设置和电量状态。
- 计时按保存的结束时间计算，重新打开后会补算剩余时间；手动修改系统时钟可能改变结果。
- 暂无跨设备同步、云端备份或桌面WidgetKit组件；悬浮窗是本地应用窗口。
- 跨应用置顶、多个桌面、全屏应用、窗口拖动缩放及不同屏幕比例仍需更多实测。

## 测试

无需模拟器即可运行核心逻辑检查：

```sh
swiftc VisualCountdown/Countdown.swift Tests/main.swift -o /tmp/visual-countdown-tests
/tmp/visual-countdown-tests
```

已通过199项断言，涵盖1–60分钟、暂停继续、重置、持久化、到期、全部分钟的表盘角度映射。Mac已实际验证表盘选时、开始/暂停、配色切换及恢复；iPhone已完成真机安装试用，模拟器已检查配色、横竖屏排布、开始后进入专注显示及点击呼出操作。完整端到端提醒测试尚未完成。

欢迎通过Issues报告问题或提交改进。提交时请说明系统版本、设备型号、重现步骤，避免上传个人账号或签名文件。

## 许可证

[MIT](LICENSE)。Copyright (c) 2026 AZ-boss。
