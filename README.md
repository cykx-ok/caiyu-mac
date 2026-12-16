**[▶ 打开菜鱼 Mac 小助手全屏导览 · 22 项功能](https://cykx-ok.github.io/?tour=caiyu-mac#lab)**　无需安装，点击菜单即可切换画面。

[![菜鱼 Mac 小助手功能预览，点击进入全屏导览](screenshots/github-tour.jpg)](https://cykx-ok.github.io/?tour=caiyu-mac#lab)

<p align="center"><img src="images/cy-c-tide-v1.png" width="88" alt="潮汐 C · 菜鱼 Mac 小助手"></p>
<h1 align="center">菜鱼 Mac 小助手 · Caiyu Mac Assistant</h1>
<p align="center">找回刚复制的文字，看懂一天的用机节奏，顺手打理桌面、窗口和一条小鱼。<br>
A native Mac menu bar companion for clipboard history, app time, network activity, desktop cards, a local tool lab and a keyboard pond.</p>
<p align="center">macOS 13+ · Apple 芯片（M1 及以后） · SwiftUI + AppKit · MIT</p>

[![版本](https://img.shields.io/github/v/release/cykx-ok/caiyu-mac?label=version&color=168078)](https://github.com/cykx-ok/caiyu-mac/releases)
[![平台](https://img.shields.io/badge/macOS-10334c)](#下载)
[![芯片](https://img.shields.io/badge/macOS-Apple%20%E8%8A%AF%E7%89%87%20%28M1%20%E5%8F%8A%E4%BB%A5%E5%90%8E%29-5b5bd6)](#下载)
[![许可](https://img.shields.io/github/license/cykx-ok/caiyu-mac?color=168078)](LICENSE)

**[下载 v0.6.0][dmg] · [ZIP][zip] · [从源码构建](#从源码构建)** · [发布说明][release] · [图文博客][blog] · [English](#english)

[安装](#下载与上手) · [0.6.0 新功能](#060-有什么新东西) · [功能](#八个页面六个桌面组件) · [隐私](#权限与数据) · [截图](#截图与演示) · [源码](#从源码构建)

## 下载与上手

| 平台 | 下载 | 系统要求 |
| --- | --- | --- |
| macOS | [v0.6.0 DMG][dmg] · [ZIP][zip] | macOS 13+ · Apple 芯片（M1 及以后） |

1. 下载 [v0.6.0 DMG][dmg]，把「菜鱼 Mac 小助手」拖到「应用程序」；也可以[下载 ZIP][zip]，解压后移进去。两个安装包都只面向 Apple 芯片（M1 及以后），要求 macOS 13 及以上。不提供 Intel 或 Windows 安装包；Intel 机型可以尝试[按本机架构构建](#从源码构建)，这里没有 Intel 实机验证。
2. 双击应用。它没有 Dock 图标：菜单栏里的小鱼图标**左键开面板、右键开快捷菜单**。首次打开如遇未验证开发者提示，这是未做 Apple 公证的 ad-hoc 签名包。确认来自本仓库的 Release 后，按 [Apple 的说明](https://support.apple.com/102445)在「系统设置 → 隐私与安全性」单独允许打开；无需关闭系统保护。
3. 想养鱼时，到「鱼塘 → 开启统计」，授予「输入监控」。开启后，关闭面板或切到其他应用也会在后台继续计数（被动 `CGEvent` 监听，只计数、不拦截按键）。只用电池、剪贴板、状态或桌面组件时，不需要给鱼塘权限。
4. 想用「实验室 → 窗口」时，点「读取窗口」后按提示到「系统设置 → 隐私与安全性 → 辅助功能」授权；不授权时其余功能照常。区域截图会调用系统截屏工具，如系统提示需要屏幕录制权限，可按系统设置授权后再试。

升级时先退出旧版，然后用新 App 替换「应用程序」里的副本。升级前可在「设置 → 鱼塘数据」导出 JSON；恢复会合并记录，不覆盖已有进度。升级会自动停用旧版「今日鱼塘」桌面卡（键盘统计只留在鱼塘页），但不会擅自新增你没有打开过的新桌面卡。要卸载，先关闭开机启动、退出应用，再移除 App，并按需撤销系统权限。

## 0.6.0 有什么新东西

- **状态 → 设备**：逐核负载（区分 P/E 核）、屏幕亮度与刷新率、按需 2 秒帧率测试、最多 24 小时的亮度变化时间流、以及本次会话的鼠标/触控板按键累计计数（不记录点击位置）。
- **实验室** 进入面板（`⌘8`）：
  - **Wi‑Fi 测点**：保存课桌/沙发等位置、手动记录 RSSI/信道/协商速率，用可校准的对数距离模型粗估距离，并明确提示单点信号不能判断方向。
  - **窗口标签管理**：参考 Chrome 标签管理器的思路，把所有窗口放在一处搜索/切换/并排/临时收起/恢复原始位置。支持 `app:`、`title:`、`-排除`、引号短语、`/正则/`；只在点「读取窗口」时读取标题，离开页面清空标题与列表，不写历史、不自动关窗。
  - **截图工作台**：手动区域截图 → 钉到桌面（可拖动浮窗）→ 复制图片或本机 OCR；只有点按钮才读取剪贴板图片。取消截图不会复制上一张。
- **组件中心升级**：我的组件 / 探索模板、真实原生卡片预览（与桌面小窗同一张卡片）、二级选项、模板非破坏补齐、⌘F 搜索、拖拽到屏幕边缘吸附、位置记忆与复位。卡片改为系统资源、网络、电池、屏幕、时钟，鱼缸可选。
- **「今日鱼塘」桌面卡下线**：从组件页、桌面、设置、右键菜单全部移除；升级迁移会把旧 `pondWidget` 开关强制写回关闭，重启不会复活。键盘统计只留在鱼塘页。
- **后台键盘统计修复**：旧版 `NSEvent` 全局监听在面板关闭后可能因权限路径失效；改为只监听不拦截的会话级 `CGEvent.tap`，并处理系统禁用后的自动恢复、唤醒和重新授权检查。
- **温度只显示测得到的项目**：Apple Silicon 的 `PMU tdie*` / `PMU2 tdie*` 晶粒测点归入 CPU/SoC；本机读不到的独立 GPU 和独立键盘测温点直接隐藏，不再显示空白 `—` 卡。本机实测可读到 CPU、电池、闪存三项。
- **电池功率拆开显示**：电池净功率（由电压与电流计算，保留真实 0 W）和适配器功率（连接器报告的额定瓦数，不是实时输入）并排显示，避免把 68 W 适配器误读成正在充入 68 W。
- **视觉与细节**：新的「潮汐 C」应用图标、桌面卡视觉、状态页网络读数与布局修整；窄屏、明暗主题、减弱动态与键盘焦点检查。

调研与取舍见 [产品调研笔记](docs/caiyu/RESEARCH.md) 和 [设计取舍与统计口径](docs/caiyu/INSIGHTS.md)。

## 八个页面，六个桌面组件

| 页面 | 能做什么 |
| --- | --- |
| 电池 | 看电量、充放状态、健康度、循环次数、电池净功率与适配器功率，以及养护建议。在系统支持充电上限时可选 80%–100% 五档。 |
| 剪贴板 | 最近 50 条文本历史；搜索高亮、匹配计数、置顶、复制回系统剪贴板、删除或清空。文本历史只在内存。 |
| 组件 | **我的组件 / 探索模板**：原生预览、二级选项（如资源底部信息、上传速率、电池健康、屏幕活跃时长、时钟问候）、模板只补齐缺失组件不改已有设置或位置、全部开关、重置位置。 |
| 风扇 | 看实时转速、系统模式和趋势；支持的单风扇机型可用预设或滑杆临时提高转速，最长 5 分钟，也可以手动恢复「系统自动」。 |
| 温度 | 只显示本次实测可读的项目：Apple Silicon 上 CPU/SoC 来自 `PMU tdie*`（不混入板温或校准参考），另有电池、闪存；读不到的独立 GPU/键盘测点直接隐藏，不拿机内温度冒充键盘温度。打开页面约每 2 秒刷新。 |
| 鱼塘 | 累计成长、Mac / Windows 键盘热力图、17 项成就、14 种原创鱼类图鉴和可分享周报图片。Windows 是热力图键盘布局选项，不是 Windows 版应用。后台统计在关闭面板后继续。 |
| 状态 | 子页：今日（活跃、空闲、开屏、应用切换与资源）、应用（1/7/30 天、用时/切换排行、工作标记）、网络（实时曲线、峰值、断连、Wi-Fi 信号）、**设备**（逐核负载、亮度/刷新率/帧率测试、亮度时间流、点击计数）。 |
| 实验室 | 子页：**Wi‑Fi**（位置测点、校准、距离粗估）、**窗口**（窗口标签管理：搜索、切换、并排及失败回滚、临时收起、跨屏恢复）、**截图**（区域截图、剪贴板图片显式读取、钉桌面、复制、本机 OCR）。 |

桌面组件是应用管理的非 key 浮动小窗，不是系统小组件库里的 WidgetKit 组件；应用退出后不显示。

| 组件 | 一眼能看到什么 |
| --- | --- |
| 系统资源 | CPU、内存、磁盘占用、负载提示；可选底部网络上下行与电量。 |
| 网络 | 当前路径、实时下载/上传速率与近 2 分钟趋势；可只显示下载。 |
| 电池 | 电量、电池净功率、适配器功率；可显示健康度、循环与容量。 |
| 屏幕 | 屏幕亮度、刷新率；可显示今日活跃时长（需开启用机统计）。 |
| 时钟 | 大号时间、日期、可选时段问候与今日进度环，每 30 秒更新。 |
| 桌面鱼缸（可选） | 随等级和主题变化的小鱼、水草、珊瑚和星海；默认关闭。 |

**组件默认与升级规则**：全新安装默认开启系统资源、网络、电池、屏幕、时钟五个核心组件，鱼缸默认关闭。旧版升级只保留你原先开启过的系统资源 / 时钟 / 鱼缸选择，不会自动打开新卡；旧「今日鱼塘」键一律迁移为关闭，并在新归档 `desktopWidgets.v2` 中不再存在。拖到屏幕边缘会吸附（22 pt 内），位置自动记住；收起不会丢位置；「重置位置」回到屏幕右上/左上两列默认排列。只开时钟/鱼缸等非监控卡并收起面板时，不跑 CPU/内存/磁盘的 2 秒采样；网络卡开启时需要实时网络计数。系统开启「减少动态效果」时，鱼塘和鱼缸可静看。

**鱼塘怎么养？** 一次敲击是一粒鱼粮；长按产生的重复键不计，系统安全输入开启时不计。等级、成就和鱼种按累计记录解锁，休息不掉级。鱼塘和热力图可按今日、近 7 天或累计回看；键位画像描述按键分布，不推断左右手或输入错误。桌面不再提供键盘统计卡。

| 面板内快捷键 / Panel shortcut | 操作 / Action |
| --- | --- |
| `⌘1`–`⌘8` | 切换八个页面 / Switch tabs |
| `⌘,` · `⌘D` · `⌘Q` | 设置 · 切主题 · 退出 / Settings · Theme · Quit |
| `⌘⇧K` | 鱼塘页开启或暂停统计 / Start or pause tracking on the Pond page |
| `⌘F` | 组件中心搜索组件或模板 / Focus Widget Center search |
| `Return` | 剪贴板搜索框复制第一条；组件搜索/窗口搜索切换或打开第一条 / Copy or open the first match |
| 方向键 / `Tab` | 窗口列表移动选择与聚焦按钮 / Move through the window list |

## 截图与演示

<p align="center"><img src="screenshots/sea-device.png" width="31%" alt="设备页逐核负载、亮度时间流与帧率测试"> <img src="screenshots/sea-widgets-center.png" width="31%" alt="组件中心原生预览与模板"> <img src="screenshots/sea-lab-wifi.png" width="31%" alt="实验室 Wi-Fi 测点与校准"></p>

<p align="center"><img src="screenshots/sea-lab-windows.png" width="31%" alt="实验室窗口标签管理"> <img src="screenshots/sea-lab-screenshot.png" width="31%" alt="实验室截图与 OCR"> <img src="screenshots/sea-widget-battery.png" width="31%" alt="电池卡片净功率与适配器功率"></p>

左键点菜单栏小鱼打开面板，按 `⌘7` 进入「状态」，按 `⌘8` 进入「实验室」。也可以直接右键直达今日、应用、网络、剪贴板、实验室或窗口标签管理。无需账号，统计留在本机。所有截图使用隔离示例数据或本机公开传感器读数，不读取你的鱼塘、窗口或剪贴板。

`--pond-snapshots` 当前生成 **60 张**独立样本，覆盖 276/356 pt、日间/深海、Mac/Windows 键盘布局、空记录状态、状态四子页、设备页、组件中心、实验室三子页和新桌面卡。演示 GIF 从这些示例界面帧合成，不是屏幕录像：

<details>
<summary>播放当前源码演示 GIF / Play the current-source demo</summary>

<img src="screenshots/demo-current.gif" width="400" alt="当前源码：设备、实验室、组件中心、桌面卡与用机状态">

</details>

<details>
<summary>用机、工作应用与菜单栏网速演示 / Mac Insights</summary>

<img src="screenshots/demo-insights.gif" width="400" alt="开启记录、查看工作用时、流量和菜单栏选项">

</details>

<details>
<summary>浏览当前源码全部 60 张截图的索引 / All 60 current-source screenshots</summary>

| 主题 | 文件前缀 | 覆盖 |
| --- | --- | --- |
| 日间 / Day | `day-*` | 窄屏概览/热力图（Mac 与 Windows 布局）/空记录/成就/图鉴/报告、宽屏工作台、状态四子页（含窄屏）、设置、设备与亮度时间流、组件中心与桌面卡、实验室 Wi-Fi/窗口/截图 |
| 深海 / Deep Sea | `sea-*` | 同上全部页面与状态，配套深色目录与设置 |

逐张文件保存在 [`screenshots/`](screenshots/)：

| 设备 · 深海 / Device | 组件中心 · 日间 / Widgets | 网络卡片 · 日间 | 电池卡片 · 深海 |
| --- | --- | --- | --- |
| ![设备](screenshots/sea-device.png) | ![组件](screenshots/day-widgets-center.png) | ![网络卡片](screenshots/day-widget.png) | ![电池卡片](screenshots/sea-widget-battery.png) |

| 实验室 Wi‑Fi · 日间 | 实验室 窗口 · 深海 | 实验室 截图 · 日间 | 实验室 截图 · 深海 |
| --- | --- | --- | --- |
| ![Wi-Fi 测点](screenshots/day-lab-wifi.png) | ![窗口标签管理](screenshots/sea-lab-windows.png) | ![截图工作台](screenshots/day-lab-screenshot.png) | ![截图工作台](screenshots/sea-lab-screenshot.png) |

| 状态 · 日间 | 状态 · 深海 | 窄屏设备 · 深海 | 窄屏设备 · 日间 |
| --- | --- | --- | --- |
| ![今日用机](screenshots/day-insights.png) | ![今日用机](screenshots/sea-insights.png) | ![窄屏设备](screenshots/sea-276-device.png) | ![窄屏设备](screenshots/day-276-device.png) |

| 窄屏 Mac 热力图 · 日间 | 窄屏 Windows 热力图 · 日间 | 窄屏概览 · 深海 | 宽屏鱼塘 · 深海 |
| --- | --- | --- | --- |
| ![日间 Mac 热力图](screenshots/day-276-heatmap.png) | ![日间 Windows 热力图](screenshots/day-276-heatmap-win.png) | ![深海概览](screenshots/sea-276-overview.png) | ![深海宽屏鱼塘](screenshots/sea-356-overview.png) |

</details>

## 从源码构建

需要 macOS 13+、Xcode Command Line Tools（Swift 5.9 或更新版本）、Python 3 及 `rsvg-convert`（Homebrew 的 `librsvg` 提供）。`build.sh` 按当前 Mac 架构编译，用本地 ad-hoc 签名。运行时不依赖这些构建工具。

```bash
bash build.sh
open 'build/菜鱼 Mac 小助手.app'
app='build/菜鱼 Mac 小助手.app/Contents/MacOS/Caiyu'
"$app" --check
"$app" --check --activity-only
"$app" --check --menu-only
"$app" --pond-check
"$app" --pond-ui-check
"$app" --pond-desktop-check
"$app" --pond-snapshots
codesign --verify --deep --strict 'build/菜鱼 Mac 小助手.app'
```

`--check` 执行模型断言（含设备、Wi‑Fi、窗口回滚、截图/OCR 解析、组件迁移/吸附与后台监听）并输出 `build/` 下的诊断图；`--pond-snapshots` 在 `screenshots/` 生成隔离样本。涉及窗口焦点的 `--pond-ui-check` 需当前会话可聚焦。可用 `tools/soak.sh 7200 build/soak-final` 对已构建程序做 2 小时连续隔离回归，记录起止时间、提交和二进制 SHA-256。

```bash
swiftc -O tools/slideshow.swift -o build/slideshow
./build/slideshow screenshots screenshots/demo-current.gif current
./build/slideshow screenshots screenshots/demo-insights.gif insights
```

SwiftUI 负责面板界面，AppKit 管理菜单栏、桌面卡片和钉图浮窗；源码在 [`Sources/`](Sources/)，临时风扇控制助手在 [`Helper/`](Helper/)。历史版本见 [GitHub Releases][releases]。

## 权限与数据

- **鱼塘 / 输入监控**：在 Mac 上统计键位计数、按小时汇总、活跃天数和解锁记录；不保存输入文本、顺序、每次敲击的时间戳或应用名称。系统安全输入开启时不计数。在支持输入监控的 macOS 上使用被动会话级 `CGEvent.tap`（只监听、不拦截），关闭面板或应用在后台时仍统计；系统因超时/用户输入禁用 tap 时自动恢复，唤醒或回到应用时复查。每日明细保留最近 7 个自然日，累计统计留在本机；你随时可以暂停或清空。
- **窗口管理 / 辅助功能**：只有点「读取窗口」才读取其他常规应用的窗口标题、位置、最小化状态和前方顺序。窗口标题和列表只保留在内存，离开实验室窗口页或关闭面板即清空，不写历史、不导出、不自动关闭或休眠窗口；恢复位置只在进程内存保留 AX 引用和原始坐标。没有辅助功能权限时显示说明，不影响其他页面。充电上限调整也只在主动操作时使用辅助功能。
- **截图、剪贴板与 OCR**：剪贴板文本默认开启，最近 50 条与置顶只存内存，退出即清；会跳过标有密码管理器、敏感、临时等已知标记的内容，**未标记的敏感文本仍可能被记录**。剪贴板图片不会自动捕获，只在点「读取剪贴板图片」时读取并跳过敏感标记，限 30 MB/12000 px。区域截图由系统交互截屏工具提供（可能需要屏幕录制权限），只写一个立即删除的临时文件；取消或失败不复制/钉上一张。钉图最多 5 张、只在内存；OCR 用本机 Vision（中/英），识别文字可显式复制，但不会进入被动剪贴板文本历史。文件架仍是候选，本版未实现。
- **电脑活动 / 默认关闭**：从开启起按日统计前台应用名称、标识、活跃秒数与进入前台的次数。连续 5 分钟无输入后计为空闲，息屏和睡眠不计。开屏指屏幕唤醒，不是解锁。活动统计不读窗口标题、网页地址或输入内容，不依赖鱼塘权限。
- **工作标记**：仅将标记的应用标识保存为本机偏好，直至取消或清除数据。工作用时按当前标记计算，浏览器等混用应用无法区分具体工作内容。
- **网络与 Wi‑Fi**：按日累计可用网卡收发字节、采样峰值和 macOS 路径断连（默认关闭，最多 30 天）；流量可能含局域网传输，零流量不等于断网，不检测互联网延迟/丢包；断网通知仅在路径从可用变为不可用时触发。Wi‑Fi 实验室只读取当前连接 RSSI/信道/协商速率，不扫描周围网络、不读热点名称/BSSID；位置标签、最多 200 个测点/24 个位置和校准值只存本机；距离是对数模型粗估，单点不能定方向。
- **设备与温度**：逐核负载来自内核计数，P/E 标签只按 IORegistry 实测映射；亮度时间流只在设备页打开时采样，存亮度百分比与时间（最多 24 小时/512 点），存档读不懂时暂停写入不覆盖；点击计数只读取系统累计值（左/右/其他键），不记录位置或目标。温度只显示本次实测存在且可读的传感器，Apple Silicon 的 `PMU tdie*`/`PMU2 tdie*` 映射为 CPU/SoC 晶粒测点，不混入板温/校准参考；没有独立 GPU 或键盘测温点就隐藏对应卡片。适配器功率是额定瓦数，不是实时输入；机内温度不代表键盘或皮肤温度。
- **保留与导出**：活动和网络历史独立开关，最多 30 个自然日。可在设置里导出 JSON 或清除，导出不含工作标记、Wi-Fi 测点、实时曲线和窗口信息。无法识别的活动存档会暂停写入，可先另存原档再决定是否清除。详见[设计取舍与统计口径](docs/caiyu/INSIGHTS.md)与[调研笔记](docs/caiyu/RESEARCH.md)。

备份和周报由你主动导出，包含汇总统计，不含输入文本。发布或提交问题时，建议先检查截图、剪贴板内容和统计是否愿意公开。[反馈问题][issues]

## English

Caiyu Mac Assistant keeps battery status, clipboard history, desktop cards, fan RPM, temperatures, network status, optional app activity, and a small local tool lab within reach of your menu bar. No account, telemetry, cloud sync, or third-party runtime dependencies; the core app works offline.

**Install and open.** The [v0.6.0 DMG][dmg] and [ZIP][zip] require macOS 13 or later on **Apple Silicon (M1 or later)**. No Intel or Windows installer is published; Intel Macs can try [building for the host architecture](#从源码构建), but Intel hardware is not tested here. Move the `.app` to Applications and open it: there is no Dock icon. Left-click the menu bar fish for the panel; right-click for shortcuts. If macOS blocks the ad-hoc-signed, unnotarized app, follow [Apple’s guide](https://support.apple.com/102445) after confirming it came from this repository.

**What’s new in 0.6.0.** The Status page gains a Device tab: per-core load (P/E labels only from measured IORegistry pairs), display brightness/refresh rate, an on-demand two-second frame-callback test, a 24-hour brightness timeline, and session mouse/trackpad click totals without locations. The new Lab tab (`⌘8`) offers Wi‑Fi spot measurements with an explicitly approximate calibrated distance, a tab-manager-style window workspace (explicit read, search syntax with `app:`, `title:`, `-exclude`, quotes and `/regex/`, switch, side-by-side with rollback when the second window refuses, temporary minimize, and in-memory multi-screen restore; titles clear on leaving and windows are never auto-closed), and a screenshot workbench (manual region capture, explicit clipboard image read, up to five in-memory pinned floating windows, copy image, on-device Vision OCR that does not feed the passive clipboard text history). The Widget Center now has My Widgets / Explore Templates, native previews, per-card options, additive-only templates, edge snapping and position reset; the old Today Pond keyboard card is retired and its legacy switch is forced off on upgrade. The keyboard Pond now counts in the background with a passive session-level CGEvent tap that survives the panel closing, and the temperature page hides sensors that this Mac cannot actually read (on Apple Silicon, `PMU tdie*`/`PMU2 tdie*` feed CPU/SoC while missing independent GPU/keyboard sensors are removed rather than shown as dashes). Battery readings separate battery net power from the adapter’s rated power.

**Panels and privacy.** Eight pages: Battery, Clipboard, Widgets, Fan, Temperature, Pond, Status (Today, Apps, Network, Device) and Lab (Wi‑Fi, Windows, Screenshot). Six optional desktop cards: System Resources, Network, Battery, Screen, Clock and Aquarium (default off; five core cards default on for fresh installs). Panels are app-managed non-key floating windows, not WidgetKit widgets. Pond tracking uses Input Monitoring only and stores aggregates (seven days of daily detail plus lifetime locally), never typed text, input order, per-event timestamps or app names; Secure Input and key repeats are skipped. Window titles exist only in memory while the page is open, and window restore data stays in process memory. Region screenshots use the system interactive screenshot tool (Screen Recording permission may be required), write a temporary file that is removed immediately, and never paste the previous image on cancel. Clipboard text history (50 items plus pins) stays in memory; unmarked sensitive text may still be captured. Clipboard images and OCR only run on explicit button presses and stay in memory; OCR text does not enter the text history. Activity, network history and network-loss alerts are opt-in, kept locally for up to 30 days. Accessibility is used for the window lab only after you click Read Windows, and for charge-limit changes when you explicitly adjust them. Temperature cards exist only for readings actually available on the current Mac; adapter power is the connector’s rated value, not live input power. Fan control depends on hardware; there is no fan control on fanless Macs.

**Build or get help.** Install Xcode Command Line Tools (Swift 5.9+), Python 3 and `rsvg-convert` (`librsvg`), then run the [build and self-check commands](#从源码构建). The 60 isolated screenshots and demo GIFs of the current source are in the gallery above; use `tools/soak.sh 7200 build/soak-final` for the two-hour isolated regression. Back up Pond data from Settings before moving to another Mac; restore merges statistics. Before removing the app, turn off launch at login, quit it and revoke any permissions you no longer need. Read the [release notes][release], [product research](docs/caiyu/RESEARCH.md), the [illustrated project story][blog] (Chinese), or [file an issue][issues].

## License

[MIT](LICENSE) © 2026 cykx-ok

[dmg]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.6.0/CaiyuAssistant-0.6.0.dmg
[zip]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.6.0/CaiyuAssistant-0.6.0.zip
[release]: https://github.com/cykx-ok/caiyu-mac/releases/tag/v0.6.0
[releases]: https://github.com/cykx-ok/caiyu-mac/releases
[blog]: https://cykx-ok.github.io/posts/10/
[issues]: https://github.com/cykx-ok/caiyu-mac/issues
