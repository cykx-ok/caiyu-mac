<p align="center"><img src="screenshots/icon.png" width="88" alt="菜鱼小助手图标 / Caiyu Assistant icon"></p>
<h1 align="center">菜鱼小助手 · Caiyu Assistant</h1>
<p align="center">把电池、剪贴板和系统状态收进 macOS 菜单栏，再养一条靠敲键盘长大的鱼。<br>
A native macOS menu bar toolkit with a fish that grows as you type.</p>
<p align="center">macOS 13+ · Apple Silicon 安装包 / prebuilt app · SwiftUI + AppKit · MIT</p>

**[下载 DMG][dmg]** · [下载 ZIP][zip] · [v0.5.0 发布说明][release] · [图文博客][blog] · [English](#english)

平时点菜单栏找刚复制的文字、看电池和温度；不用打开主面板，也能在桌面瞥一眼资源、时钟和今天的敲击目标。应用无需账号，没有运行时第三方依赖，核心功能可离线使用。鱼塘统计单独授权，和日常工具互不捆绑。

<p align="center"><img src="screenshots/pond-night.png" width="310" alt="深海主题的键盘鱼塘：小鱼、进化等级、今日目标和 24 小时敲击节奏"></p>

[安装](#下载与上手) · [功能](#六个页面四个桌面组件) · [隐私](#权限与数据) · [截图与演示](#截图与演示) · [源码](#从源码构建)

## v0.5.0 有什么新变化

- **今日目标**：在「鱼塘」进化卡里选 5,000 / 8,000 / 12,000 / 20,000 次，默认 8,000。桌面「今日鱼塘」同步显示进度，达标后出现杏色环和勾章。切到近 7 天或累计，目标仍然只算今天。
- **风扇趋势**：有可读传感器时，显示最近最多 40 个转速样本；趋势只供查看，不会改变风扇设定。
- **组件一键开关**：「组件」页和菜单栏右键都能全部开启或收起，也能重置位置。收起不丢拖动位置。
- **剪贴板更好找**：搜索高亮、匹配计数、一键清除搜索词；回车复制第一条结果，置顶项优先。

## 下载与上手

1. 下载 [v0.5.0 DMG][dmg]，把「菜鱼小助手」拖到「应用程序」；也可以[下载 ZIP][zip]，解压后移进去。两个安装包均为 **arm64（Apple Silicon），要求 macOS 13+**。未提供 Intel 或 Windows 安装包；Intel 可以尝试[按本机架构构建](#从源码构建)，这里没有 Intel 实机验证。
2. 双击应用。它没有 Dock 图标：菜单栏里的剪贴板图标**左键开面板、右键开快捷菜单**。首次打开如遇未验证开发者提示，这是未做 Apple 公证的 ad-hoc 签名包。确认来自本仓库的 Release 后，按 [Apple 的说明](https://support.apple.com/102445)在「系统设置 → 隐私与安全性」单独允许打开；无需关闭系统保护。
3. 想养鱼时，到「鱼塘 → 开启统计」，授予「输入监控」。若授权后仍未开始，确认授权的是「应用程序」中的这份 App，退出再打开。只用电池、剪贴板或桌面组件时，不需要给鱼塘权限。

升级时先退出旧版，然后用新 App 替换「应用程序」里的副本。升级或换机前可在「设置 → 鱼塘数据」导出 JSON；恢复会合并记录，不覆盖已有进度。要卸载，先关闭开机启动、退出应用，再移除 App，并按需撤销系统权限。

## 六个页面，四个桌面组件

| 页面 | 能做什么 |
| --- | --- |
| 电池 | 看电量、充放状态、健康度、循环次数和养护建议。在系统本身支持充电上限时，可从助手选择 80%–100% 的五档设定。 |
| 剪贴板 | 最近 50 条文本历史；搜索、置顶、复制回系统剪贴板、删除或清空。 |
| 组件 | 逐项开关或批量显隐，管理置顶和位置；拖动后的摆放会保存。 |
| 风扇 | 看实时转速、系统模式和趋势；支持的单风扇机型可用预设或滑杆临时提高转速，最长 5 分钟，也可以手动恢复「系统自动」。 |
| 温度 | 看可读的 CPU、GPU、电池、闪存和独立键盘测点。页面打开时约每 2 秒刷新；没有独立键盘测点就显示 `—`，不拿机内温度冒充。 |
| 鱼塘 | 看成长、每日目标、Mac / Windows 键盘热力图、17 项成就、14 种鱼的图鉴和可分享的周报图片。Windows 是热力图的键盘布局选项，不是 Windows 版应用。 |

桌面四个组件是应用管理的独立小窗，并非系统小组件库里的 WidgetKit 组件：

| 组件 | 一眼能看到什么 |
| --- | --- |
| 系统资源卡片 | CPU、内存、磁盘、网络上下行速率、电量和负载提示。 |
| 今日鱼塘 | 等级、今日敲击 / 目标、连续天数、领游键、24 小时节奏。 |
| 桌面鱼缸 | 随等级和主题变化的小鱼、水草、珊瑚和星海。 |
| 桌面时钟 | 时间、日期、时段问候和当日进度环，每 30 秒更新。 |

新装默认开启剪贴板记录和四个组件，置顶默认关闭。齿轮打开设置，可切换日间 / 深海、管理开机启动和备份。系统开启「减少动态效果」时，鱼塘和鱼缸可静看；关闭资源卡并收起面板后，周期性资源采样会停止。

**鱼塘怎么养？** 一次敲击是一粒鱼粮；长按产生的重复键不计。累计 100、500、2,000、5,000、15,000、50,000、100,000、300,000、1,000,000 次分别进化，休息不掉级。鱼塘和热力图可以按今日、近 7 天或累计回看，报告聚焦今天与一周的习惯；目标是给自己看的刻度，不衡量工作效率。

| 面板内快捷键 / Panel shortcut | 操作 / Action |
| --- | --- |
| `⌘1`–`⌘6` | 切换六个页面 / Switch tabs |
| `⌘,` · `⌘D` · `⌘Q` | 设置 · 切主题 · 退出 / Settings · Theme · Quit |
| `⌘⇧K` | 鱼塘页开启或暂停统计 / Start or pause tracking on the Pond page |
| `Return` | 剪贴板搜索框复制第一条结果 / Copy the first match from clipboard search |

## 权限与数据

- **鱼塘 / 输入监控**：在 Mac 上统计键位计数、按小时汇总、活跃天数和解锁记录；不保存输入文本、顺序、每次敲击的时间戳或应用名称。系统安全输入开启时不计数。每日明细保留最近 7 个自然日，累计统计留在本机；你随时可以暂停。
- **剪贴板 / 默认开启**：只记录新复制的文本，最近 50 条历史和单独置顶的内容都只存内存，退出即清。会跳过标有密码管理器、敏感、临时等已知标记的剪贴板内容；**未标记的敏感文本仍可能被记录**。有需要可暂停或清空历史。
- **充电上限 / 辅助功能**：仅在你主动调整上限时使用辅助功能操作系统设置。没有对应系统选项，或助手提示未能确认时，请以系统设置为准。查看电量无需此权限。
- **温度与风扇 / 机型限制**：读数只来自设备可读的传感器。无风扇机型不能调速，多风扇机型只显示第一台风扇。手动加速需管理员确认并受安全条件限制，不建议为了调速改变系统安全设置。

备份和周报由你主动导出，包含汇总统计，不含输入文本。发布或提交问题时，建议先检查截图、剪贴板内容和统计是否愿意公开。[反馈问题][issues]

## 截图与演示

<details>
<summary>播放 v0.5.0 界面轮播 GIF / Play the v0.5.0 interface demo</summary>

<img src="screenshots/demo.gif" width="400" alt="v0.5.0 界面轮播：菜单栏工具、四个桌面组件和键盘鱼塘">

以示例数据渲染应用界面后合成，非实机录屏。 / Assembled from app renders with sample data, not a screen recording.

</details>

| 日间鱼塘 / Day Pond | 深海鱼塘 / Deep Sea Pond | 组件中心 / Widgets |
| --- | --- | --- |
| ![日间鱼塘](screenshots/pond-day.png) | ![深海鱼塘](screenshots/pond-night.png) | ![组件中心](screenshots/widgets.png) |

| 目标进行中 / In progress | 今日达标 / Goal reached |
| --- | --- |
| ![今日目标进行中](screenshots/widget-pond.png) | ![今日目标已达成](screenshots/widget-pond-goal.png) |

<details>
<summary>查看完整截图 / Full screenshot gallery</summary>

| 系统资源 / System resources | 桌面时钟 / Clock | 桌面鱼缸 / Aquarium |
| --- | --- | --- |
| ![系统资源](screenshots/widget-resource.png) | ![桌面时钟](screenshots/widget-clock.png) | ![桌面鱼缸](screenshots/aquarium.png) |

| 电池 / Battery | 剪贴板 / Clipboard | 风扇 / Fan | 温度 / Temperature |
| --- | --- | --- | --- |
| ![电池](screenshots/battery.png) | ![剪贴板](screenshots/clipboard.png) | ![风扇](screenshots/fan.png) | ![温度](screenshots/temperature.png) |

| Mac 键盘 / Mac layout | Windows 键盘 / Windows layout | 设置 / Settings |
| --- | --- | --- |
| ![Mac 热力图](screenshots/heatmap-mac.png) | ![Windows 热力图](screenshots/heatmap-windows.png) | ![设置](screenshots/settings.png) |

| 成就 / Achievements | 图鉴 / Collection | 习惯报告 / Report | 周报图片 / Weekly poster |
| --- | --- | --- | --- |
| ![成就](screenshots/achievements.png) | ![图鉴](screenshots/species.png) | ![习惯报告](screenshots/report.png) | ![周报图片](screenshots/report-poster.png) |

</details>

## 从源码构建

需要 macOS 13+、Xcode Command Line Tools（Swift 5.9 或更新版本）、Python 3 及 `rsvg-convert`（Homebrew 的 `librsvg` 提供）。`build.sh` 按当前 Mac 架构编译，用本地 ad-hoc 签名。运行时不依赖这些构建工具。

```bash
bash build.sh
open 'build/菜鱼小助手.app'
'./build/菜鱼小助手.app/Contents/MacOS/Caiyu' --check
codesign --verify --deep --strict 'build/菜鱼小助手.app'
```

`--check` 执行模型断言，并以示例数据生成两套主题下的页面、组件和周报截图。使用 `--demo` 可打开演示窗口；要直达鱼塘，用 `open 'build/菜鱼小助手.app' --args --open-window`。

```bash
swiftc -O tools/slideshow.swift -o build/slideshow
./build/slideshow build screenshots/demo.gif
```

SwiftUI 负责面板界面，AppKit 管理菜单栏和四个桌面小窗；源码在 [`Sources/`](Sources/)，临时风扇控制助手在 [`Helper/`](Helper/)。历史版本见 [GitHub Releases][releases]。

## English

Caiyu Assistant keeps battery status, clipboard history, desktop panels, fan RPM and temperatures within reach of your macOS menu bar. Its optional Keyboard Pond turns key counts into a growing fish. No account, telemetry or third-party runtime dependencies; the core app works offline.

**Install and open.** The [v0.5.0 DMG][dmg] and [ZIP][zip] require macOS 13 or later on **Apple Silicon (arm64)**. No Intel or Windows installer is published for this release. The build script targets the host architecture, but Intel is not tested here. Move the `.app` to Applications, then open it and look for the clipboard icon in the menu bar (no Dock icon). Left-click for the panel, right-click for shortcuts. If macOS blocks the ad-hoc-signed, unnotarized app, follow [Apple’s guide](https://support.apple.com/102445) to approve this specific app only after confirming it came from this repository.

**What you can do.** Check charge state, battery health and cycles; search, pin and reuse recent clipboard text; check temperatures and recent fan RPM; or manage four draggable desktop panels (system resources, Today’s Pond, aquarium and clock). All four panels and clipboard history are on by default, with always-on-top off. Settings offers Day / Deep Sea themes, launch at login and Pond backup/restore. The panels belong to the app and are not WidgetKit widgets.

**What’s new in v0.5.0.** Choose a daily goal of 5,000, 8,000, 12,000 or 20,000 presses (default 8,000); the Pond page and its desktop panel share that goal. The desktop ring gets an apricot check badge when reached. Fan charts use up to 40 samples. The Widgets page and right-click menu can show or hide all panels and reset their positions. Clipboard search now highlights matches and shows a count, with a button to clear the query.

**A pond that grows with you.** Review daily, seven-day and lifetime typing stats, switch between Mac and Windows **key layouts** in the heatmap, unlock 17 achievements and 14 collectible species, or export a weekly recap image. Level progression is cumulative; taking a day off does not undo it.

**Permissions and limits.** Enable tracking in the Pond page and allow Input Monitoring only if you want key counts. It stores aggregates (recent daily details for seven calendar days, lifetime totals locally), never typed text, input order, per-event timestamps or app names. Secure Input is skipped. Clipboard history (50 recent items plus pins) stays in memory and clears on quit; unmarked sensitive text may still be captured. Charge-limit changes need Accessibility and the matching option in macOS System Settings. Fan/temperature availability depends on hardware; a supported single fan can be temporarily boosted with administrator approval. There is no fan control on fanless Macs.

**Build or get help.** Install Xcode Command Line Tools (Swift 5.9+), Python 3 and `rsvg-convert` (`librsvg`), then run the [build and self-check commands](#从源码构建). Back up your Pond data from Settings before moving to another Mac; restore merges the statistics. Before removing the app, turn off launch at login, quit it and revoke any permissions you no longer need. Read the [release notes][release], see the [illustrated project story][blog] (Chinese), or [file an issue][issues].

## License

[MIT](LICENSE) © 2026 cykx-ok

[dmg]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.5.0/CaiyuAssistant-0.5.0.dmg
[zip]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.5.0/CaiyuAssistant-0.5.0.zip
[release]: https://github.com/cykx-ok/caiyu-mac/releases/tag/v0.5.0
[releases]: https://github.com/cykx-ok/caiyu-mac/releases
[blog]: https://cykx-ok.github.io/posts/10/
[issues]: https://github.com/cykx-ok/caiyu-mac/issues
