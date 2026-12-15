<p align="center"><img src="screenshots/icon.png" width="96" alt="菜鱼小助手图标 / Caiyu Assistant icon"></p>
<h1 align="center">菜鱼小助手 · Caiyu Assistant</h1>
<p align="center">住在 macOS 菜单栏里的本地小工具：电池、剪贴板、四个桌面小组件、风扇、温度，还有一条靠敲键盘长大的鱼。<br>
A local-first menu bar toolkit for macOS — battery, clipboard, four desktop widgets, fan, temperature, and a fish that grows as you type.</p>
<p align="center">
  <img src="https://img.shields.io/badge/macOS-13%2B-5b5bd6?style=flat-square" alt="macOS 13+">
  <img src="https://img.shields.io/badge/SwiftUI-Swift%205.9-5b5bd6?style=flat-square" alt="SwiftUI">
  <img src="https://img.shields.io/badge/%E8%AF%AD%E8%A8%80-%E4%B8%AD%E6%96%87%20%7C%20English-3fbf7f?style=flat-square" alt="中文 / English">
  <img src="https://img.shields.io/badge/%E6%95%B0%E6%8D%AE-%E6%9C%AC%E5%9C%B0%E5%AD%98%E5%82%A8-5b5bd6?style=flat-square" alt="数据本地存储">
  <img src="https://img.shields.io/badge/license-MIT-5b5bd6?style=flat-square" alt="MIT">
</p>
<p align="center">本地存储 · 无需注册 · 离线可用 · 无第三方依赖<br>
Local-first · No account · Works offline · No third-party dependencies</p>

[下载安装](#下载安装--download) · [桌面小组件](#桌面小组件--desktop-widgets) · [键盘鱼塘](#键盘鱼塘--keyboard-pond) · [界面截图](#界面截图--screenshots) · [从源码构建](#从源码构建--build-from-source) · [隐私说明](#隐私说明--privacy) · [English](#english)

![菜鱼小助手 v0.5 界面预览：电池、剪贴板、四个桌面小组件、风扇、温度与鱼塘](screenshots/demo.gif)

> v0.5.0 新增每日敲击目标（鱼塘页 + 桌面鱼塘小组件联动）、风扇转速趋势、组件全部开启 / 收起、剪贴板搜索高亮与清空，以及更顺手的菜单栏右键操作。演示由 `--check` 渲染的真实界面截图合成；安装包见下方下载。
> v0.5.0 adds a daily typing goal synced with the pond widget, a fan RPM sparkline, bulk widget show/hide, clipboard search highlighting and a richer right-click menu. The preview is assembled from real `--check` renders; see the download table below.

## 下载安装 / Download

| 平台 | 文件 | 系统要求 |
| --- | --- | --- |
| macOS | [CaiyuAssistant-0.5.0.dmg](https://github.com/cykx-ok/caiyu-mac/releases/latest)（或 `.zip`） | macOS 13+，Apple Silicon / Intel |

打开 dmg，把「菜鱼小助手」拖到 Applications，双击启动。它是菜单栏应用，没有 Dock 图标：左键点菜单栏上的剪贴板图标打开面板，右键打开快捷菜单（开关单个 / 全部桌面小组件、重置组件位置、直达鱼塘、退出），⌘Q 退出。首次启动如提示「未验证的开发者」，右键 → 打开。

首次使用建议：到「鱼塘」页点「开启统计」，允许「输入监控」，之后每次启动会自动续上统计；四个桌面小组件与剪贴板记录默认开启，可在「组件」页和设置里随时调整。面板右上角的齿轮（⌘,）可以打开设置，太阳 / 月亮按钮一键切换日间 / 深海主题。

## 桌面小组件 / Desktop widgets

四个独立的小面板默认开启，像桌面小卡片一样停在屏幕右侧，可自由拖动并自动记住位置；在「组件」页或菜单栏右键菜单可以逐项开关、全部开启 / 收起、切换「置于其他窗口上方」、一键「重置位置」。

| 小组件 | 内容 |
| --- | --- |
| 系统资源卡片 | CPU / 内存 / 磁盘三环仪表（数值变化带缓动），网络上下行速率与电量；CPU 或内存吃紧时状态会变成「负载偏高 / 内存吃紧」 |
| 今日鱼塘 | 每日目标进度环（可用「今日目标」旁的菜单切换 5,000 / 8,000 / 12,000 / 20,000，达标后进度环与数字变为杏色并出现达标徽章）、今日敲击 / 目标、连击天数、领游键与 24 小时节奏柱状图 |
| 桌面时钟 | 大号时间、日期、按时段变化的问候语与今日进度环，每 30 秒刷新 |
| 桌面鱼缸 | 会游动的小鱼、水草、气泡、海星与月亮，跟随主题与鱼塘等级变化 |

## 六个页面 / Six pages

| 页面 | 做什么 | 默认 |
| --- | --- | --- |
| 电池 | 电量环形仪表、充放状态、健康度、循环次数、5 档充电上限（80–100%），并根据状态给出养护建议 | 开 |
| 剪贴板 | 只记录新复制的文本，按时间倒序，点击回填并复制，可搜索（高亮匹配、显示结果数、一键清除）、回车复制第一条、置顶、删除；密码管理器与敏感类型自动跳过 | 记录开启 |
| 组件 | 统一开关系统资源卡片、今日鱼塘、桌面鱼缸、桌面时钟，全部开启 / 收起，控制置顶与重置位置 | 四个组件开启，置顶关闭 |
| 风扇 | 实时转速与透明状态标签，安静 / 均衡 / 强劲 / 最高四个预设，自绘转速滑杆、近 40 秒转速趋势与 5 分钟临时加速，可随时恢复系统自动 | 系统自动 |
| 温度 | 键盘温度（若机型有独立传感器）与 CPU / GPU / 电池 / 闪存温度，每 2 秒刷新，给出散热建议 | 开 |
| 鱼塘 | 键盘统计与成长：热力图、成就、图鉴、习惯报告、桌面鱼缸 | 统计需授权一次，之后自动 |

## 设置与备份 / Settings & backup

点面板右上角的齿轮（或按 ⌘,）打开设置：

- **通用**：开机自动启动、界面主题（日间 / 深海），登录后在菜单栏待命不打开窗口。
- **桌面小组件**：集中开关系统资源卡片、今日鱼塘、桌面鱼缸、桌面时钟；置顶、位置重置和拖动提示在「组件」页。
- **鱼塘数据**：导出 JSON 备份到桌面，或在换机 / 重装后恢复。备份只含键位计数、累计经验、解锁记录，不含输入内容；恢复时与现有记录合并，只增不减。
- **更省电**：弹窗关闭、鱼缸被完全遮住时暂停场景动画；桌面卡片和弹窗都不可见时停止资源采样；桌面时钟每 30 秒才刷新一次。

## 键盘鱼塘 / Keyboard pond

每敲一次键喂一粒鱼粮。累计 100、500、2,000、5,000、15,000、50,000、100,000、300,000、1,000,000 次分别进化，从泡泡鱼苗长到百万星海鲸；休息不会降级。等级越高场景越丰富：Lv.3 起有水草，Lv.4 珊瑚，Lv.5 气泡，Lv.6 海星，Lv.7 月亮，Lv.8 星海。最常用的三个键会变成跟游的小鱼。

鱼塘页有五个子视图，共用「今日 / 近 7 天 / 累计」范围：

| 子视图 | 内容 |
| --- | --- |
| 鱼塘 | 等级、海域、进化进度、每日目标进度（点百分比旁菜单切换 5k / 8k / 12k / 20k 目标，和桌面鱼塘小组件联动）、今日次数、连击与活跃天数、24 小时频率图、常用键小鱼，「桌面鱼缸」开关 |
| 热力图 | 整块键盘按次数点亮，最热的键换成杏色；可切换 **Mac / Windows 键盘布局**（底行与 ⌘⌥⌃ / Win Alt Ctrl 的叫法随之变化）；显示覆盖键位数、左右手与共用比例、偏爱的行排、前五名键位 |
| 成就 | 17 项成就按累计记录解锁：万次敲击、快捷键大师、深夜码农、七日连击、左右开弓…… |
| 图鉴 | 14 种鱼由不同习惯吸引：空格鳐、回车旗鱼、夜光水母、百万星海鲸……点卡片看条件与进度 |
| 报告 | 今日结算、近 7 天汇总、习惯画像（文字创作者 / 快捷键达人 / 精雕细琢型 / 导航探索者 / 数字猎手 / 均衡全能型）、作息类型、左右手与行排偏好、键位覆盖率、修正率、敲击构成；可把周报图片保存到桌面或直接分享 |

桌面鱼缸是一个独立的小面板，小鱼在桌面上游动，可拖动并记住位置，跟随日间 / 深海主题。

## 界面截图 / Screenshots

| 系统资源卡片 | 今日鱼塘 |
| --- | --- |
| ![系统资源卡片](screenshots/widget-resource.png) | ![今日鱼塘](screenshots/widget-pond.png) |

| 桌面时钟 | 今日鱼塘（目标已达成） |
| --- | --- |
| ![桌面时钟](screenshots/widget-clock.png) | ![今日鱼塘达标](screenshots/widget-pond-goal.png) |

| 桌面鱼缸 | 电池 | 剪贴板 |
| --- | --- | --- |
| ![桌面鱼缸](screenshots/aquarium.png) | ![电池](screenshots/battery.png) | ![剪贴板](screenshots/clipboard.png) |

| 组件中心 | 风扇 | 温度 |
| --- | --- | --- |
| ![组件中心](screenshots/widgets.png) | ![风扇](screenshots/fan.png) | ![温度](screenshots/temperature.png) |

| 鱼塘（日间） | 鱼塘（深海） |
| --- | --- |
| ![鱼塘日间](screenshots/pond-day.png) | ![鱼塘深海](screenshots/pond-night.png) |

| 热力图（Mac 布局） | 热力图（Windows 布局） |
| --- | --- |
| ![热力图 Mac](screenshots/heatmap-mac.png) | ![热力图 Windows](screenshots/heatmap-windows.png) |

| 成就 | 图鉴 |
| --- | --- |
| ![成就](screenshots/achievements.png) | ![图鉴](screenshots/species.png) |

| 习惯报告 | 可分享的周报图片 |
| --- | --- |
| ![报告](screenshots/report.png) | ![周报](screenshots/report-poster.png) |

| 设置与备份 |
| --- |
| ![设置](screenshots/settings.png) |

## 从源码构建 / Build from source

需要 Xcode Command Line Tools（Swift 5.9+）和 `rsvg-convert`（用来把 `docs/caiyu/banner.svg` 的元素渲染成图标与插画）。

```bash
bash build.sh                 # 产出 build/菜鱼小助手.app
open build/菜鱼小助手.app      # 启动；--args --open-window 可直接打开到鱼塘页
./build/菜鱼小助手.app/Contents/MacOS/Caiyu --check   # 自检：数据模型断言 + 双主题截图到 build/
```

`--check` 会渲染日间 / 深海两套完整页面、四个桌面小组件、设置页与可分享周报图；`tools/slideshow.swift` 用这些真实截图合成 README 的轮播 GIF：

```bash
swiftc -O tools/slideshow.swift -o build/slideshow
./build/slideshow build screenshots/demo.gif
```

`--demo` 会用模拟数据在独立窗口里轮播六个页面与鱼塘子视图，供实时录屏；`tools/makegif.swift` 可以把录屏转成 GIF：

```bash
swiftc -O tools/makegif.swift -o build/makegif
screencapture -v -V 21 demo.mov
./build/makegif demo.mov out.gif 7 640 <x> <y> <w> <h>
```

## 隐私说明 / Privacy

- 不联网，不上传，不注册。
- 剪贴板：只在你开启「记录新复制的文本」后读取新复制的内容，最多 50 条，置顶与历史仅存内存，退出即清除；带密码管理器标记或系统敏感类型的内容会跳过。
- 键盘鱼塘：只记录键位次数、每小时总数、累计经验、活跃天数与解锁时间；不记录字符、输入顺序、逐次时间戳或应用名称。每日明细保留 7 个自然日，累计计数长期保留在本机偏好设置。系统安全输入（如密码框）期间自动跳过。
- 风扇与温度：只读取传感器；手动风扇需要管理员权限，可随时恢复系统自动。

## English

Caiyu Assistant is a native macOS menu bar app written in SwiftUI with no third-party dependencies. Everything stays on your Mac: no network, no account, no analytics.

**Desktop widgets**

Four separate panels are enabled by default and stack along the right edge of your desktop. Drag them anywhere — the position is remembered. The Widgets page or the menu bar right-click menu can toggle each widget, show or hide all widgets, switch "above other windows", or reset all positions.

- **System resource card** — CPU / memory / disk rings with eased updates, live network throughput and battery, with a "load high / memory tight" status when needed.
- **Today's pond** — daily goal ring (switch between 5,000 / 8,000 / 12,000 / 20,000 presses a day from the goal menu next to the goal label; turns apricot with a check badge when reached), today's presses / goal, streak, leading key and a 24-hour rhythm chart.
- **Desktop clock** — large time, date, time-of-day greeting and a day-progress ring, refreshed every 30 seconds.
- **Desktop aquarium** — animated fish, seaweed, bubbles, starfish and moon, following the theme and pond level.

**Pages**

- **Battery** — charge ring, power state, health, cycles, five charge limits (80–100%) and a contextual care tip.
- **Clipboard** — records newly copied text (on by default), newest first, click to copy back, search with match highlighting, result count and one-click clear, press return to copy the first match, pin or delete; password-manager and sensitive pasteboard types are skipped. History and pinned items live in memory and are cleared on quit.
- **Widgets** — toggle the resource card, today's pond, desktop aquarium and desktop clock; show or hide all; control always-on-top and reset widget positions.
- **Fan** — live RPM with a mode chip, Quiet / Balanced / Strong / Max presets, a custom speed slider, a 40-sample RPM sparkline, a 5-minute temporary boost and one-click restore to system auto.
- **Temperature** — keyboard sensor (if available) plus CPU, GPU, battery and flash temperatures, refreshed every 2 seconds, with a cooling suggestion.
- **Keyboard pond** — a typing tracker that turns keystrokes into fish food, with a daily press goal.

**Keyboard pond**

Every key press feeds the fish. It evolves at 100, 500, 2,000, 5,000, 15,000, 50,000, 100,000, 300,000 and 1,000,000 lifetime presses, from a bubble fry to a million-press star whale, and never loses levels. The scene gains seaweed, coral, bubbles, a starfish, the moon and a galaxy as you level up, and your three most-used keys swim along as small fish.

Set a daily typing goal from the menu next to the "今日目标" row on the Pond view; the desktop pond widget uses the same goal for its progress ring and marks the day when you reach it.

Five sub-views share a today / last 7 days / lifetime range:

- **Pond** — level, sea zone, evolution progress, daily goal progress, today's count, streak and active days, 24-hour frequency chart, and the desktop aquarium toggle.
- **Heatmap** — the whole keyboard lights up by press count with the hottest key in apricot; switch between **Mac and Windows layouts** (bottom row and ⌘⌥⌃ vs Win/Alt/Ctrl labels); shows key coverage, left/right/shared hand share, favourite row and the top five keys.
- **Achievements** — 17 milestones tracked over your lifetime (10k presses, shortcut master, night owl, seven-day streak…).
- **Collection** — 14 fish attracted by different habits (space ray, enter sailfish, night jellyfish, million-press whale…), with unlock conditions and progress.
- **Report** — today's summary, 7-day totals, a typing profile (writer / shortcut power user / polisher / navigator / number hunter / all-rounder), chronotype, hand and row preference, key coverage, correction rate and key composition; export a shareable weekly report image.

The desktop aquarium is a small separate panel where the fish swims on your desktop; drag it anywhere and it remembers the spot.

**Settings and backup**

Open Settings with the gear button in the panel header (⌘,):

- **General** — launch at login and the interface theme (Day / Deep Sea).
- **Desktop widgets** — one place to toggle the resource card, today's pond, desktop aquarium and desktop clock; always-on-top, reset and drag tips live on the Widgets page.
- **Pond data** — export a JSON backup to the Desktop, or restore it on a new Mac. The backup contains only key counts, lifetime experience and unlock dates; restoring merges with existing data and never decreases counters.
- **Less energy** — pond and aquarium animations pause when hidden; resource sampling stops while neither the card nor the panel is visible; the clock widget only refreshes every 30 seconds.

**Keyboard tracking and privacy**

The pond stores per-key counts, hourly totals, lifetime experience, active days and unlock dates — never characters, input order, per-event timestamps or app names. Daily details are kept for 7 days; lifetime counters stay in local preferences. Tracking pauses automatically during secure input (password fields). Enable it once in the pond page (macOS asks for Input Monitoring permission); it resumes on launch afterwards.

## License

MIT © 2026 cykx-ok
