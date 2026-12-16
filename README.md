<p align="center"><img src="images/cy-c-tide-v1.png" width="88" alt="潮汐 C · 菜鱼 Mac 小助手"></p>
<h1 align="center">菜鱼 Mac 小助手 · Caiyu Mac Assistant</h1>
<p align="center">找回刚复制的文字，看懂一天的用机节奏，顺手养一条小鱼。<br>
A native Mac menu bar companion for clipboard history, app time, network activity and a keyboard pond.</p>
<p align="center">macOS 13+ · Apple 芯片（M1 及以后） · SwiftUI + AppKit · MIT</p>

[![版本](https://img.shields.io/github/v/release/cykx-ok/caiyu-mac?label=version&color=168078)](https://github.com/cykx-ok/caiyu-mac/releases)
[![平台](https://img.shields.io/badge/macOS-10334c)](#下载)
[![芯片](https://img.shields.io/badge/macOS-Apple%20%E8%8A%AF%E7%89%87%20%28M1%20%E5%8F%8A%E4%BB%A5%E5%90%8E%29-5b5bd6)](#下载)
[![许可](https://img.shields.io/github/license/cykx-ok/caiyu-mac?color=168078)](LICENSE)

**[构建新版源码](#从源码构建)** · [旧版 v0.5.0 DMG][dmg] · [旧版 ZIP][zip] · [发布说明][release] · [图文博客][blog] · [English](#english)

> **版本说明**：下图和「状态」页来自 0.6.0 源码。上方 v0.5.0 安装包没有用机统计、菜单栏网速和新版键盘鱼塘。新功能请[从源码构建](#从源码构建)。

[安装](#下载与上手) · [功能](#七个页面四个桌面组件) · [隐私](#权限与数据) · [截图与演示](#截图与演示) · [源码](#从源码构建)

## 下载与上手

| 平台 | 下载 | 系统要求 |
| --- | --- | --- |
| macOS | [v0.5.0 DMG][dmg] · [ZIP][zip] | macOS 13+ · Apple 芯片（M1 及以后） |

1. 下载 [v0.5.0 DMG][dmg]，把应用（v0.5.0 包内仍名为「菜鱼小助手」）拖到「应用程序」；也可以[下载 ZIP][zip]，解压后移进去。两个安装包都只面向 Apple 芯片（M1 及以后），要求 macOS 13 及以上。不提供 Intel 或 Windows 安装包；Intel 机型可以尝试[按本机架构构建](#从源码构建)，这里没有 Intel 实机验证。
2. 双击应用。它没有 Dock 图标：菜单栏里的剪贴板图标**左键开面板、右键开快捷菜单**。首次打开如遇未验证开发者提示，这是未做 Apple 公证的 ad-hoc 签名包。确认来自本仓库的 Release 后，按 [Apple 的说明](https://support.apple.com/102445)在「系统设置 → 隐私与安全性」单独允许打开；无需关闭系统保护。
3. 想养鱼时，到「鱼塘 → 开启统计」，授予「输入监控」。若授权后仍未开始，确认授权的是「应用程序」中的这份 App，退出再打开。只用电池、剪贴板或桌面组件时，不需要给鱼塘权限。

升级时先退出旧版，然后用新 App 替换「应用程序」里的副本。升级或换机前可在「设置 → 鱼塘数据」导出 JSON；恢复会合并记录，不覆盖已有进度。要卸载，先关闭开机启动、退出应用，再移除 App，并按需撤销系统权限。

## 当前源码中的改进

- **今日**：开启「应用与屏幕统计」后，查看活跃、空闲、开屏、应用切换、24 小时分布与近 7 天活跃趋势。下方可看 CPU、内存、磁盘占用和可用空间，直达活动监视器或网络设置。
- **应用**：今天、近 7 天、近 30 天，可搜索全部前台应用，按用时或切换次数排序。点应用右侧的公文包，单独汇总工作应用用时；按当前标记回看历史，不推断效率。
- **网络**：看实时上下行曲线，鼠标悬停看指定时刻的读数。开启历史后查看流量、峰值、断连次数和时长。使用 Wi-Fi 时可查看信号强度与短时波幅。
- **菜单栏网速**：「设置 → 活动与网络 → 菜单栏显示实时网速」，也可在网络页或右键菜单切换。`↓` 下载、`↑` 上传。关闭恢复小鱼，无需开启历史记录。
- **鱼塘自然成长**：移除每日目标和连续打卡压力，等级、成就与鱼种按累计记录解锁；周报区分有记录日和无记录日。
- **风扇趋势**：有可读传感器时，显示最近最多 40 个转速样本；趋势只供查看，不会改变风扇设定。
- **组件一键开关**：「组件」页和菜单栏右键都能全部开启或收起，也能重置位置。收起不丢拖动位置。
- **剪贴板更好找**：搜索高亮、匹配计数、一键清除搜索词；回车复制第一条结果，置顶项优先。

## 七个页面，四个桌面组件

| 页面 | 能做什么 |
| --- | --- |
| 电池 | 看电量、充放状态、健康度、循环次数和养护建议。在系统本身支持充电上限时，可从助手选择 80%–100% 的五档设定。 |
| 剪贴板 | 最近 50 条文本历史；搜索、置顶、复制回系统剪贴板、删除或清空。 |
| 组件 | 逐项开关或批量显隐，管理置顶和位置；拖动后的摆放会保存。 |
| 风扇 | 看实时转速、系统模式和趋势；支持的单风扇机型可用预设或滑杆临时提高转速，最长 5 分钟，也可以手动恢复「系统自动」。 |
| 温度 | 看可读的 CPU、GPU、电池、闪存和独立键盘测点。页面打开时约每 2 秒刷新；没有独立键盘测点就显示 `—`，不拿机内温度冒充。 |
| 鱼塘 | 看累计成长、Mac / Windows 键盘热力图、17 项成就、14 种原创鱼类图鉴和可分享的周报图片。Windows 是热力图键盘布局选项，不是 Windows 版应用。 |
| 电脑状态 | 看当前网络路径、实时上下行速率与曲线；启用后查看应用活动、屏幕唤醒和最多 30 天网络汇总，并快捷打开 macOS 活动监视器与网络设置。 |

桌面四个组件是应用管理的独立小窗，并非系统小组件库里的 WidgetKit 组件：

| 组件 | 一眼能看到什么 |
| --- | --- |
| 系统资源卡片 | CPU、内存、磁盘、网络上下行速率、电量和负载提示。 |
| 今日鱼塘 | 等级、今日敲击、常用键与 24 小时节奏。 |
| 桌面鱼缸 | 随等级和主题变化的小鱼、水草、珊瑚和星海。 |
| 桌面时钟 | 时间、日期、时段问候和当日进度环，每 30 秒更新。 |

新装默认开启剪贴板记录和四个组件，置顶默认关闭。齿轮打开设置，可切换日间 / 深海、管理开机启动和备份。系统开启「减少动态效果」时，鱼塘和鱼缸可静看。关闭资源卡并收起面板后停止 CPU、内存和磁盘采样；菜单栏网速或网络历史开启时，网络计数仍每约 2 秒更新。仅开启断网提醒时只监听系统路径变化。

**鱼塘怎么养？** 一次敲击是一粒鱼粮；长按产生的重复键不计。等级、成就和鱼种按累计记录解锁，休息不掉级。鱼塘和热力图可按今日、近 7 天或累计回看；键位画像描述按键分布，不推断左右手或输入错误。

| 面板内快捷键 / Panel shortcut | 操作 / Action |
| --- | --- |
| `⌘1`–`⌘7` | 切换七个页面 / Switch tabs |
| `⌘,` · `⌘D` · `⌘Q` | 设置 · 切主题 · 退出 / Settings · Theme · Quit |
| `⌘⇧K` | 鱼塘页开启或暂停统计 / Start or pause tracking on the Pond page |
| `Return` | 剪贴板搜索框复制第一条结果 / Copy the first match from clipboard search |

## 截图与演示

<p align="center"><img src="screenshots/sea-insights.png" width="31%" alt="今日用机与开屏"> <img src="screenshots/day-apps.png" width="31%" alt="应用排行与工作标记"> <img src="screenshots/sea-network.png" width="31%" alt="网速变化与历史流量"></p>

左键点菜单栏小鱼打开面板，按 `⌘7` 进入「状态」。也可以直接右键进入今日、应用、网络或剪贴板。无需账号，统计留在本机。截图使用隔离示例数据。

下方 v0.5.0 图片和 GIF 用于记录旧版界面；当前源码的截图与演示单独标注。最新源码版本为 0.6.0，GitHub Releases 仍提供 v0.5.0 安装包。

当前源码的独立样本已另行渲染（不读取本机存档）：

| 日间应用排行 / Apps | 深海网络状态 / Network |
| --- | --- |
| ![日间应用排行](screenshots/day-apps.png) | ![深海网络状态](screenshots/sea-network.png) |

| 深海键盘工作台 · 窄屏热力图 / Deep Sea Keyboard Pond | 日间键盘工作台 · 深海概览 / Day Keyboard Pond |
| --- | --- |
| ![276 点窄屏键盘热力图](screenshots/sea-276-heatmap.png) | ![356 点工作台概览](screenshots/day-356-overview.png) |

当前源码的 44 张截图覆盖两种内容宽度、日间 / 深海主题、Mac / Windows 键盘布局、空记录状态、桌面卡片、设置和三个状态子页。演示 GIF 从这些示例界面帧制作，不是屏幕录像：

<details>
<summary>用机、工作应用与菜单栏网速演示 / Mac Insights</summary>

<img src="screenshots/demo-insights.gif" width="400" alt="开启记录、查看工作用时、流量和菜单栏选项">

</details>

<details>
<summary>播放当前源码演示 GIF / Play the current-source demo</summary>

<img src="screenshots/demo-current.gif" width="400" alt="当前源码的电脑状态、网络流量、键盘鱼塘与各页面">

</details>

<details>
<summary>播放 v0.5.0 界面轮播 GIF / Play the v0.5.0 interface demo</summary>

<img src="screenshots/demo.gif" width="400" alt="v0.5.0 界面轮播：Mac 资源、桌面组件和键盘鱼塘">

已发布 v0.5.0 的合成界面演示，非实机录屏。 / Assembled from v0.5.0 app renders, not a screen recording.

</details>

| 日间鱼塘 / Day Pond · v0.5.0 | 深海鱼塘 / Deep Sea Pond · v0.5.0 |
| --- | --- |
| ![v0.5.0 日间鱼塘](screenshots/pond-day.png) | ![v0.5.0 深海鱼塘](screenshots/pond-night.png) |

完整的当前源码样本：

<details>
<summary>查看 44 张当前源码验收截图 / Browse all 44 current-source screenshots</summary>

| 窄屏 Mac 热力图 · 日间 / Day | 窄屏 Windows 热力图 · 日间 / Day | 空记录 · 日间 / Day | 今日概览 · 日间 / Day |
| --- | --- | --- | --- |
| ![日间 Mac 窄屏热力图](screenshots/day-276-heatmap.png) | ![日间 Windows 窄屏热力图](screenshots/day-276-heatmap-win.png) | ![日间空记录状态](screenshots/day-276-empty.png) | ![日间键盘鱼塘今日概览](screenshots/day-276-overview.png) |
| 成就 · 日间 / Day | 图鉴 · 日间 / Day | 报告 · 日间 / Day | |
| ![日间窄屏累计成就](screenshots/day-276-achievements.png) | ![日间窄屏海洋图鉴](screenshots/day-276-collection.png) | ![日间窄屏统计报告](screenshots/day-276-report.png) | |

| 热力图 · 深海 / Deep Sea | Windows 布局 · 深海 / Deep Sea | 空记录 · 深海 / Deep Sea | 今日概览 · 深海 / Deep Sea |
| --- | --- | --- | --- |
| ![深海 Mac 窄屏热力图](screenshots/sea-276-heatmap.png) | ![深海 Windows 窄屏热力图](screenshots/sea-276-heatmap-win.png) | ![深海空记录状态](screenshots/sea-276-empty.png) | ![深海键盘鱼塘今日概览](screenshots/sea-276-overview.png) |
| 成就 · 深海 / Deep Sea | 图鉴 · 深海 / Deep Sea | 报告 · 深海 / Deep Sea | |
| ![深海窄屏累计成就](screenshots/sea-276-achievements.png) | ![深海窄屏海洋图鉴](screenshots/sea-276-collection.png) | ![深海窄屏统计报告](screenshots/sea-276-report.png) | |

| 宽屏工作台 · 日间 / Day | 成就 · 日间 / Day | 图鉴 · 日间 / Day | 报告 · 日间 / Day |
| --- | --- | --- | --- |
| ![日间宽屏工作台](screenshots/day-356-overview.png) | ![日间累计成就](screenshots/day-356-achievements.png) | ![日间海洋图鉴](screenshots/day-356-collection.png) | ![日间键盘统计报告](screenshots/day-356-report.png) |
| Mac 热力图 · 日间 / Day | Windows 热力图 · 日间 / Day | | |
| ![日间宽屏 Mac 热力图](screenshots/day-356-heatmap.png) | ![日间宽屏 Windows 热力图](screenshots/day-356-heatmap-win.png) | | |

| 宽屏工作台 · 深海 / Deep Sea | 成就 · 深海 / Deep Sea | 图鉴 · 深海 / Deep Sea | 报告 · 深海 / Deep Sea |
| --- | --- | --- | --- |
| ![深海宽屏工作台](screenshots/sea-356-overview.png) | ![深海累计成就](screenshots/sea-356-achievements.png) | ![深海海洋图鉴](screenshots/sea-356-collection.png) | ![深海键盘统计报告](screenshots/sea-356-report.png) |
| Mac 热力图 · 深海 / Deep Sea | Windows 热力图 · 深海 / Deep Sea | | |
| ![深海宽屏 Mac 热力图](screenshots/sea-356-heatmap.png) | ![深海宽屏 Windows 热力图](screenshots/sea-356-heatmap-win.png) | | |

| 电脑状态 · 日间 / Day | 电脑状态 · 深海 / Deep Sea | 桌面鱼塘 · 日间 / Day | 桌面鱼塘 · 深海 / Deep Sea |
| --- | --- | --- | --- |
| ![日间今日用机](screenshots/day-insights.png) | ![深海今日用机](screenshots/sea-insights.png) | ![日间今日鱼塘桌面卡](screenshots/day-widget.png) | ![深海今日鱼塘桌面卡](screenshots/sea-widget.png) |
| ![应用](screenshots/day-apps.png) | ![应用](screenshots/sea-apps.png) | ![网络](screenshots/day-network.png) | ![网络](screenshots/sea-network.png) |
| ![关闭](screenshots/day-insights-off.png) | ![关闭](screenshots/sea-insights-off.png) | ![设置](screenshots/day-insights-settings.png) | ![设置](screenshots/sea-insights-settings.png) |
| ![窄屏今日](screenshots/day-276-insights.png) | ![窄屏应用](screenshots/day-276-apps.png) | ![窄屏网络](screenshots/day-276-network.png) | |
| ![窄屏今日](screenshots/sea-276-insights.png) | ![窄屏应用](screenshots/sea-276-apps.png) | ![窄屏网络](screenshots/sea-276-network.png) | |

</details>

| 桌面资源卡片 / Resource card | 鱼塘桌面卡 / Pond card |
| --- | --- |
| ![系统资源卡片](screenshots/widget-resource.png) | ![v0.5.0 鱼塘桌面卡](screenshots/widget-pond.png) |

<details>
<summary>查看完整截图 / Full screenshot gallery</summary>

| 系统资源 / System resources | 桌面时钟 / Clock | 桌面鱼缸 / Aquarium |
| --- | --- | --- |
| ![系统资源](screenshots/widget-resource.png) | ![桌面时钟](screenshots/widget-clock.png) | ![桌面鱼缸](screenshots/aquarium.png) |

| 电池 / Battery | 剪贴板 / Clipboard | 风扇 / Fan | 温度 / Temperature |
| --- | --- | --- | --- |
| ![电池](screenshots/battery.png) | ![剪贴板](screenshots/clipboard.png) | ![风扇](screenshots/fan.png) | ![温度](screenshots/temperature.png) |

| Mac 键盘 / Mac layout | Windows 键盘 / Windows layout | 设置 / Settings | 组件 / Widgets |
| --- | --- | --- | --- |
| ![Mac 热力图](screenshots/heatmap-mac.png) | ![Windows 热力图](screenshots/heatmap-windows.png) | ![设置](screenshots/settings.png) | ![组件](screenshots/widgets.png) |

| 成就 / Achievements | 图鉴 / Collection | 习惯报告 / Report | 周报图片 / Weekly poster |
| --- | --- | --- | --- |
| ![成就](screenshots/achievements.png) | ![图鉴](screenshots/species.png) | ![习惯报告](screenshots/report.png) | ![周报图片](screenshots/report-poster.png) |

</details>

## 从源码构建

需要 macOS 13+、Xcode Command Line Tools（Swift 5.9 或更新版本）、Python 3 及 `rsvg-convert`（Homebrew 的 `librsvg` 提供）。`build.sh` 按当前 Mac 架构编译，用本地 ad-hoc 签名。运行时不依赖这些构建工具。

```bash
bash build.sh
open 'build/菜鱼 Mac 小助手.app'
'./build/菜鱼 Mac 小助手.app/Contents/MacOS/Caiyu' --check
'./build/菜鱼 Mac 小助手.app/Contents/MacOS/Caiyu' --check --menu-only
'./build/菜鱼 Mac 小助手.app/Contents/MacOS/Caiyu' --pond-snapshots
codesign --verify --deep --strict 'build/菜鱼 Mac 小助手.app'
```

`--check` 执行模型断言，并输出构建目录中的诊断截图。`--pond-snapshots` 在 `screenshots/` 生成隔离样本，包括窄屏、宽屏、两种主题、两种键盘布局和电脑状态页。使用 `--demo` 可打开演示窗口；要直达鱼塘，用 `open 'build/菜鱼 Mac 小助手.app' --args --open-window`。

```bash
swiftc -O tools/slideshow.swift -o build/slideshow
./build/slideshow screenshots screenshots/demo-current.gif current
./build/slideshow screenshots screenshots/demo-insights.gif insights
```

SwiftUI 负责面板界面，AppKit 管理菜单栏和四个桌面小窗；源码在 [`Sources/`](Sources/)，临时风扇控制助手在 [`Helper/`](Helper/)。历史版本见 [GitHub Releases][releases]。

## 权限与数据

- **鱼塘 / 输入监控**：在 Mac 上统计键位计数、按小时汇总、活跃天数和解锁记录；不保存输入文本、顺序、每次敲击的时间戳或应用名称。系统安全输入开启时不计数。每日明细保留最近 7 个自然日，累计统计留在本机；你随时可以暂停。
- **电脑活动 / 默认关闭**：从开启起按日统计前台应用名称、标识、活跃秒数与进入前台的次数。切换应用时结算上一段，其余时间约每 10 秒更新。连续 5 分钟无输入后计为空闲，息屏和睡眠不计。开屏指屏幕唤醒，不是解锁。看视频、读长文时可能计为空闲。活动统计不读窗口标题、网页地址或输入内容，不依赖鱼塘权限。
- **工作标记**：仅将标记的应用标识保存为本机偏好，直至取消或清除数据。工作用时按当前标记计算，浏览器等混用应用无法区分具体工作内容。
- **网络历史与通知 / 默认关闭**：按日累计可用网卡收发字节、采样峰值和 macOS 路径断连；流量可能包含局域网传输。零流量不等于断网；「未连接」仅指系统报告路径不可用，不检测互联网可达性、延迟或丢包。断网通知仅在路径从可用变为不可用时触发。网络页显示时按需读取当前 Wi-Fi 信号，不扫描周围网络，不读取热点名称。信号和吞吐曲线仅在内存中保存最多约两分钟。
- **保留与导出**：活动和网络历史独立开关，最多 30 个自然日。可在设置里导出 JSON 或清除，导出不含工作标记、Wi-Fi 信号和实时曲线。无法识别的存档会暂停写入，可先另存原档再决定是否清除。详见[设计取舍与统计口径](docs/caiyu/INSIGHTS.md)。
- **剪贴板 / 默认开启**：只记录新复制的文本，最近 50 条历史和单独置顶的内容都只存内存，退出即清。会跳过标有密码管理器、敏感、临时等已知标记的剪贴板内容；**未标记的敏感文本仍可能被记录**。有需要可暂停或清空历史。
- **充电上限 / 辅助功能**：仅在你主动调整上限时使用辅助功能操作系统设置。没有对应系统选项，或助手提示未能确认时，请以系统设置为准。查看电量无需此权限。
- **温度与风扇 / 机型限制**：读数只来自设备可读的传感器。无风扇机型不能调速，多风扇机型只显示第一台风扇。手动加速需管理员确认并受安全条件限制，不建议为了调速改变系统安全设置。

备份和周报由你主动导出，包含汇总统计，不含输入文本。发布或提交问题时，建议先检查截图、剪贴板内容和统计是否愿意公开。[反馈问题][issues]

## English

Caiyu Mac Assistant keeps battery status, clipboard history, desktop panels, fan RPM, temperatures, network status and optional app activity within reach of your menu bar. New source features are not included in the published v0.5.0 installer. No account, telemetry or third-party runtime dependencies; the core app works offline.

**Install and open.** The [v0.5.0 DMG][dmg] and [ZIP][zip] require macOS 13 or later on **Apple Silicon (M1 or later)**. No Intel or Windows installer is published; Intel Macs can try [building for the host architecture](#从源码构建), but Intel hardware is not tested here. Move the `.app` to Applications, then open it and look for the clipboard icon in the menu bar (no Dock icon). Left-click for the panel, right-click for shortcuts. If macOS blocks the ad-hoc-signed, unnotarized app, follow [Apple’s guide](https://support.apple.com/102445) to approve this specific app only after confirming it came from this repository.

**What you can do.** Check charge state, battery health and cycles; search, pin and reuse recent clipboard text; check temperatures and recent fan RPM; or manage four draggable desktop panels (system resources, Today’s Pond, aquarium and clock). The Mac Insights page shows live network throughput and path status, optional daily app usage and screen wakes; you can switch the menu bar to download/upload rates or enable a local network-loss notification. Activity, network history and alerts are opt-in; history is stored locally for up to 30 days. Settings offers Day / Deep Sea themes, launch at login and Pond backup/restore. The panels belong to the app and are not WidgetKit widgets.

**Current source updates.** Click the menu bar fish and press `⌘7` for Today, Apps and Network. Search and rank apps over 1, 7 or 30 calendar days. Mark work apps with the briefcase to total their active foreground time. Screen wakes are not unlocks. Five minutes without input starts idle time. Network charts show throughput, sampled peaks and path outages, not internet latency. Wi-Fi signal readings stay in memory. The menu bar rate switch does not require network history. The pond grows without daily goals or streaks. Fan trend shows up to 40 recent RPM samples when readable sensors exist, for viewing only. The Widgets page and the menu bar right-click menu can show or hide all desktop panels at once and reset their positions. Clipboard search highlights matches, counts them, clears the query in one click, copies the first result on `Return` and keeps pinned items first.

**A pond that grows with you.** Review daily, seven-day and lifetime typing stats, switch between Mac and Windows **key layouts** in the heatmap, unlock 17 achievements and 14 collectible species, or export a weekly recap image. Level progression is cumulative; taking a day off does not undo it.

**Permissions and limits.** Enable tracking in the Pond page and allow Input Monitoring only if you want key counts. It stores aggregates (recent daily details for seven calendar days, lifetime totals locally), never typed text, input order, per-event timestamps or app names. Secure Input is skipped. Clipboard history (50 recent items plus pins) stays in memory and clears on quit; unmarked sensitive text may still be captured. Charge-limit changes need Accessibility and the matching option in macOS System Settings. Fan/temperature availability depends on hardware; a supported single fan can be temporarily boosted with administrator approval. There is no fan control on fanless Macs.

**Build or get help.** Install Xcode Command Line Tools (Swift 5.9+), Python 3 and `rsvg-convert` (`librsvg`), then run the [build and self-check commands](#从源码构建). Screenshots and demo GIFs of the current source are in the gallery above. Back up your Pond data from Settings before moving to another Mac; restore merges the statistics. Before removing the app, turn off launch at login, quit it and revoke any permissions you no longer need. Read the [release notes][release], see the [illustrated project story][blog] (Chinese), or [file an issue][issues].

## License

[MIT](LICENSE) © 2026 cykx-ok

[dmg]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.5.0/CaiyuAssistant-0.5.0.dmg
[zip]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.5.0/CaiyuAssistant-0.5.0.zip
[release]: https://github.com/cykx-ok/caiyu-mac/releases/tag/v0.5.0
[releases]: https://github.com/cykx-ok/caiyu-mac/releases
[blog]: https://cykx-ok.github.io/posts/10/
[issues]: https://github.com/cykx-ok/caiyu-mac/issues