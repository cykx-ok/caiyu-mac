**[▶ 打开菜鱼 Mac 小助手全屏导览 · 22 项功能](https://cykx-ok.github.io/?tour=caiyu-mac#lab)**　无需安装，点击菜单即可切换画面。

[![菜鱼 Mac 小助手功能预览，点击进入全屏导览](screenshots/github-tour.jpg)](https://cykx-ok.github.io/?tour=caiyu-mac#lab)

<p align="center"><img src="images/cy-c-tide-v1.png" width="88" alt="潮汐 C · 菜鱼 Mac 小助手"></p>
<h1 align="center">菜鱼 Mac 小助手 · Caiyu Mac Assistant</h1>
<p align="center">找回刚复制的文字，看懂硬件、键盘与一天的节奏，顺手打理桌面、窗口和截图。<br>
A local-first Mac menu bar companion for hardware and kernel insight, keyboard and pointer records, clipboard history, app time, desktop cards and a tool lab.</p>
<p align="center">macOS 13+（Ventura 及以上） · Apple 芯片 / Intel · SwiftUI + AppKit · MIT</p>

[![版本](https://img.shields.io/github/v/release/cykx-ok/caiyu-mac?label=version&color=168078)](https://github.com/cykx-ok/caiyu-mac/releases)
[![平台](https://img.shields.io/badge/macOS-10334c)](#下载)
[![芯片](https://img.shields.io/badge/macOS-Apple%20Silicon%20%26%20Intel-5b5bd6)](#下载)
[![许可](https://img.shields.io/github/license/cykx-ok/caiyu-mac?color=168078)](LICENSE)

**[下载 Apple Silicon 版][dmg-arm64] · [Intel 版][dmg-intel] · [从源码构建](#从源码构建)** · [发布说明][release] · [图文博客][blog] · [English](#english)

[安装](#下载与上手) · [0.9.0 新功能](#090-有什么新东西) · [功能](#七个页面五个桌面组件) · [隐私](#权限与数据) · [截图](#截图与演示) · [源码](#从源码构建)

## 下载与上手

| 芯片 | 下载 | 系统要求 |
| --- | --- | --- |
| Apple Silicon（M1 / M2 / M3 / M4…） | [v0.9.0 ARM64 DMG][dmg-arm64] · [ZIP][zip-arm64] | macOS 13 Ventura 及以上 |
| Intel（x86_64） | [v0.9.0 Intel DMG][dmg-intel] · [ZIP][zip-intel] | macOS 13 Ventura 及以上（Intel 机型需能升级到 Ventura） |

1. 在左上角苹果菜单 →「关于本机」确认芯片：Apple M… 选 **Apple Silicon** 包，Intel 选 **Intel** 包（仅支持 macOS，没有 Windows 版）。下载对应 DMG，把「菜鱼 Mac 小助手」拖到「应用程序」；也可以下载同名 ZIP 解压后移进去。**两个版本都要求 macOS 13 Ventura 及以上**，macOS 12 及更早系统不支持；Apple Silicon 与 Intel 版不能混用。
2. 双击应用。它没有 Dock 图标：菜单栏里的小鱼图标**左键开面板、右键开快捷菜单**。首次打开如遇未验证开发者提示，这是未做 Apple 公证的 ad-hoc 签名包。确认来自本仓库的 Release 后，按 [Apple 的说明](https://support.apple.com/102445)在「系统设置 → 隐私与安全性」单独允许打开；无需关闭系统保护。
3. **新手设置会首次自动弹出**：一张卡检查一项权限（输入监控、辅助功能、屏幕录制、通知），逐项点击申请或跳过；之后可在「设置 → 新手设置与权限 → 打开向导」或右键菜单「新手设置与权限…」重新打开。全部权限可选，不授权也能使用电池、硬件、活动、剪贴板与桌面组件。
4. 想记录键盘时，到「键盘记录 → 开启统计」，授予「输入监控」。开启后，关闭面板或切到其他应用也会在后台继续计数（被动 `CGEvent` 监听，只计数、不拦截按键）。想用「实验室 → 窗口」时，点「读取窗口」后按提示到「系统设置 → 隐私与安全性 → 辅助功能」授权；区域截图会调用系统截屏工具，如系统提示需要屏幕录制权限，可按系统设置授权后再试。

升级时先退出旧版，然后用对应芯片的新 App 替换「应用程序」里的副本；0.9.0 保留 0.8.0 的新手设置（权限向导），首次进入会自动打开一次，也可随时从设置重新打开。升级前可在「设置 → 键盘记录数据」导出 JSON；恢复会合并记录，不覆盖已有进度。0.7.0 会把 0.6 的「桌面鱼缸」下线并从组件归档中移除，旧桌面组件偏好与位置（除已下线的卡片）保留；旧「今日鱼塘」桌面卡也不会复活。要卸载，先关闭开机启动、退出应用，再移除 App，并按需撤销系统权限。

## 0.9.0 有什么新东西

- **电池页把适配器讲清楚了**：顶部卡片不再写含糊的「适配器功率」。使用电池时显示「未接电源 · 当前由电池供电」；插电时显示「67 W · 额定功率 · 非实时耗电」。「充电与电池寿命」卡新增「功率怎么算」说明：电池净功率 = 电池电压 × 电池电流（正数充进电池，负数从电池流出）；充电器标称功率与协商档位上限（电压 × 电流，如 20 V × 3.35 A ≈ 67 W）只说明最多能供多少，不是此刻实际耗电；macOS 不提供墙插实时输入功率。桌面电池卡同步改用「电源适配器」文案，并修正预计时间来源标注（系统估算 / 容量与电流粗估）。
- **键盘记录修复与改名到位**：
  - 修复点了「开启统计」跳到系统设置授权后返回，仍停留在「需输入监控权限」、需要再点一次才能开始的问题；现在从系统设置或权限向导回来 / 重新打开键盘记录页会自动同步权限，之前点过开启的会直接续上统计。
  - 修复 Caps Lock 只记录一半次数的问题（开启算、关闭不算）。
  - 完成去鱼塘化：概览卡和桌面键盘卡改为键帽图案；「图鉴」改名「里程碑」，用键帽徽标替代鱼形；「进化」改为「阶段」；成就、空状态和报告文案改成键盘/记录用语。内部存储 ID 不变，旧记录与解锁时间继续保留。
- **双架构发布与系统标注**：GitHub Release 同时提供 **Apple Silicon（arm64）** 与 **Intel（x86_64）** 的 DMG 和 ZIP。两个包都要求 **macOS 13 Ventura 及以上**；Apple Silicon 版适用于 M1 及以后，Intel 版适用于能升级 Ventura 的 Intel Mac。构建脚本新增 `CAIYU_ARCH` / `CAIYU_OUT_DIR`；本版用 Xcode 16.4 构建，Intel 版已在 Apple Silicon 的 Rosetta 2 下通过完整诊断、82 张快照、焦点与桌面卡审计；未在实体 Intel 硬件上验证。

## 0.8.0 有什么新东西

- **新手设置 / 权限向导**：首次启动（以及从 0.7 升级后的首次进入）自动弹出；在「设置 → 新手设置与权限 → 打开向导」或菜单栏右键「新手设置与权限…」可随时重开。进入后逐项检测并申请，不再把所有权限说明堆在一个设置页里。
- **一张卡只讲一项权限**：输入监控（键盘记录）、辅助功能（窗口标签管理与充电上限）、屏幕录制（区域截图）、通知（断网提醒）。卡片写明用途、数据边界、系统设置路径，并用「待申请 / 已授权 / 未授权 / 不可用」实时标示状态。
- **按状态变化的单一主按钮**：未申请时「申请」触发系统授权提示；未授权时变为「打开系统设置」；已授权时变为「下一步」并在最后进入权限总览。另提供「跳过此项」「上一步」「稍后设置」「打开系统设置 ↗」「重新检测」；总览可点击任意一项回看。
- **只读检测，不主动打扰**：启动和轮询只调用 `CGPreflight*` / `AXIsProcessTrusted` / 通知设置读取，不弹系统权限框；只有点击「申请」才会调用 `CGRequest*` / `AXIsProcessTrustedWithOptions` / `requestAuthorization`。授权状态每 1.2 秒轮询仅在向导打开时运行，从系统设置返回或应用重新激活也会立即刷新。
- 屏幕录制授权后 macOS 可能要求重新打开菜鱼；向导会明确提示。通知授权只代表系统允许通知，断网提醒仍需在设置里单独开启。
- **测试与样本**：`--check` 增加 `OnboardingCheck`（目录、状态机、申请与设置跳转、持久化、步骤导航、预览隔离）；`--pond-snapshots` 增加新手向导宽/窄屏与日间/深海样本，共 80 张。

## 0.7.0 有什么新东西

- **菜单栏不再乱跳**：修掉实时网速标题变化导致的 `NSStatusItem` 宽度抖动。图标模式固定 30 pt、网速模式固定 118 pt，网速文本左对齐、等宽数字；切换模式才改变宽度，更新读数时位置不动。
- **「鱼塘」正名「键盘记录」**：标签、页面标题、快捷键说明、设置、菜单与备份文件名统一改名；内部计数格式和输入监控权限不变。
- **桌面鱼缸下线**：移除桌面鱼缸卡片、模板、设置入口和右键项。组件存储升级到 `desktopWidgets.v3`：从 0.6 的 v2 归档迁移时过滤掉 `aquarium`，保留其余卡片/选项/位置；v1 旧键也会被清理，重启不会复活。键盘记录页保留一条小鱼作为品牌签名。
- **新的「硬件」一级页（`⌘2`）**：
  - **内核**：每秒读取逐核负载、P/E 核簇均值、内核态/用户态/空闲 tick 占比、1/5/15 分钟 load average、运行时间、Darwin 内核版本、常驻/压缩内存、swap 与热状态。只在子页打开且面板可见时采样。
  - **屏幕**：内置屏亮度与显示模式；约 1 秒连续采样的实时 `CVDisplayLink` 帧率与帧间隔（明确标注是显示刷新回调，不是某个游戏的渲染 FPS）。亮度时间流改为应用运行期间每 60 秒采样，亮度变化立刻记录、平稳每 5 分钟留点，最多 24 小时 / 512 点。
  - **点击**：今日左键/右键/其他键、本次会话累计、近 7 天堆叠柱状图。每 5 秒按系统累计计数器增量记账，本机保留 14 天；首次启动只建立基线。macOS 不区分触控板与鼠标，因此不冒充“触控板专用”数据，也不保存位置。
  - **风扇 / 温度**：收纳到硬件子页；风扇临时加速、温度实测隐藏策略保持不变。
- **电池页更完整**：新增充电与电池寿命卡：健康度（满充容量 ÷ 设计容量）、满充/设计容量、电池净功率（V × I）、预计续航/充满（系统时间优先，否则按容量 ÷ 电流粗估并标注）、适配器额定/协商上限（例如 20 V × 3.39 A ≈ 67.8 W）。仍然不把适配器标称瓦数当成墙插实时输入功率。
- **实验室（`⌘7`）**：保留 Wi‑Fi 位置测点（最多 24 个位置 / 200 点）、窗口标签管理（显式读取、`app:`/`title:`/排除/引号/正则搜索、并排失败回滚、临时收起、跨屏恢复、离开清空标题）和截图工作台（钉桌面最多 5 张、显式读取剪贴板图片、本机 Vision OCR）。
- **组件中心**：五张核心卡（系统资源、网络、电池、屏幕、时钟）加「我的组件 / 探索模板」、原生预览、二级选项、只增不减模板、⌘F 搜索、边缘吸附与位置复位。

调研与取舍见 [产品调研笔记](docs/caiyu/RESEARCH.md) 和 [设计取舍与统计口径](docs/caiyu/INSIGHTS.md)。

## 七个页面，五个桌面组件

| 页面 | 能做什么 |
| --- | --- |
| 电池 | 电量、充放状态、健康度、容量、循环次数、电池净功率、预计续航/充满、电源适配器（标称功率与协商档位上限，非实时功耗）和养护建议；系统支持充电上限时可选 80%–100% 五档。 |
| 硬件 | 子页：**内核**（逐核 P/E 负载、内核态/用户态/空闲、load average、uptime、Darwin、常驻/压缩内存、swap、热状态）、**风扇**（实时转速、系统模式、趋势、支持机型的 5 分钟临时加速）、**温度**（只显示可读测点）、**屏幕**（亮度、刷新率、实时帧率、亮度时间流）、**点击**（今日/会话/近 7 天左右键）。 |
| 键盘记录 | 累计阶段、Mac / Windows 键盘热力图、17 项成就、14 个键帽里程碑和可分享周报图片。Windows 是热力图键盘布局选项，不是 Windows 版应用。后台统计在关闭面板后继续。 |
| 活动 | 子页：今日（活跃、空闲、开屏、应用切换与资源）、应用（1/7/30 天、用时/切换排行、工作标记）、网络（实时曲线、峰值、断连、Wi-Fi 信号）。 |
| 组件 | **我的组件 / 探索模板**：原生预览、二级选项、模板非破坏补齐、全部开关与位置复位。 |
| 剪贴板 | 最近 50 条文本历史；搜索高亮、匹配计数、置顶、复制回系统剪贴板、删除或清空。文本历史只在内存。 |
| 实验室 | 子页：**Wi‑Fi**（位置测点、校准、距离粗估）、**窗口**（窗口标签管理：搜索、切换、并排及失败回滚、临时收起、跨屏恢复）、**截图**（区域截图、剪贴板图片显式读取、钉桌面、复制、本机 OCR）。 |

桌面组件是应用管理的非 key 浮动小窗，不是系统小组件库里的 WidgetKit 组件；应用退出后不显示。

| 组件 | 一眼能看到什么 |
| --- | --- |
| 系统资源 | CPU、内存、磁盘占用、负载提示；可选底部网络上下行与电量。 |
| 网络 | 当前路径、实时下载/上传速率与近 2 分钟趋势；可只显示下载。 |
| 电池 | 电量、电池净功率、电源适配器；可显示健康度、循环与容量。 |
| 屏幕 | 屏幕亮度、刷新率；可显示今日活跃时长（需开启用机统计）。 |
| 时钟 | 大号时间、日期、可选时段问候与今日进度环，每 30 秒更新。 |

**组件默认与升级规则**：全新安装默认开启系统资源、网络、电池、屏幕、时钟五张卡。0.5 → 0.6 升级只保留原先选择过的系统资源 / 时钟，不自动打开新卡；0.6 → 0.7 从 `desktopWidgets.v2` 迁移到 `desktopWidgets.v3`，保留其余已选卡片和全部卡片选项，过滤已下线的鱼缸。拖到屏幕边缘会吸附（22 pt 内），位置自动记住；收起不会丢位置；「重置位置」回到屏幕右上/左上两列默认排列。只开时钟等非监控卡并收起面板时，不跑 CPU/内存/磁盘的 2 秒采样；网络卡开启时需要实时网络计数。系统开启「减少动态效果」时装饰动效显示静帧。

**键盘怎么记？** 一次有效敲击计一次；长按产生的重复键不计，系统安全输入开启时不计。阶段、成就和里程碑按累计记录解锁，休息不掉级。键盘记录和热力图可按今日、近 7 天或累计回看；键位画像只描述按键分布，不推断左右手或输入错误。桌面不提供键盘统计卡。

| 面板内快捷键 / Panel shortcut | 操作 / Action |
| --- | --- |
| `⌘1`–`⌘7` | 电池 · 硬件 · 键盘记录 · 活动 · 组件 · 剪贴板 · 实验室 |
| `⌘,` · `⌘D` · `⌘Q` | 设置 · 切主题 · 退出 / Settings · Theme · Quit |
| `⌘⇧K` | 键盘记录页开启或暂停统计 / Start or pause keyboard tracking |
| `⌘F` | 组件中心搜索组件或模板 / Focus Widget Center search |
| `Return` | 剪贴板搜索框复制第一条；组件搜索/窗口搜索切换或打开第一条；权限向导执行主操作 / Copy, open or confirm the primary action |
| 方向键 / `Tab` | 窗口列表移动选择与聚焦按钮 / Move through the window list |

## 截图与演示

<p align="center"><img src="screenshots/sea-onboarding.png" width="31%" alt="新手设置：权限向导深海主题"> <img src="screenshots/day-onboarding.png" width="31%" alt="新手设置：权限向导日间主题"> <img src="screenshots/day-onboarding-summary.png" width="31%" alt="权限检查总览"></p>

<p align="center"><img src="screenshots/sea-hardware-kernel.png" width="31%" alt="硬件内核页：逐核负载、内核态与用户态、负载与内存"> <img src="screenshots/sea-hardware-screen.png" width="31%" alt="硬件屏幕页：亮度、实时帧率与亮度时间流"> <img src="screenshots/sea-hardware-clicks.png" width="31%" alt="硬件点击页：今日、会话与近 7 天左右键"></p>

<p align="center"><img src="screenshots/sea-battery.png" width="31%" alt="电池页：使用电池时的净功率与未接电源"> <img src="screenshots/day-battery-plugged.png" width="31%" alt="电池页：插电时的电源适配器与功率怎么算"> <img src="screenshots/sea-widgets-center.png" width="31%" alt="组件中心原生预览与模板"></p>
<p align="center"><img src="screenshots/sea-356-overview.png" width="31%" alt="键盘记录概览：键帽图案与阶段"> <img src="screenshots/sea-356-collection.png" width="31%" alt="键盘记录里程碑：键帽徽标"> <img src="screenshots/sea-lab-windows.png" width="31%" alt="实验室窗口标签管理"></p>

<p align="center"><img src="screenshots/sea-lab-wifi.png" width="31%" alt="实验室 Wi-Fi 测点与校准"> <img src="screenshots/sea-lab-screenshot.png" width="31%" alt="实验室截图与 OCR"> <img src="screenshots/sea-widget-battery.png" width="31%" alt="电池卡片净功率与电源适配器"></p>

左键点菜单栏小鱼打开面板，`⌘1`–`⌘7` 切换页面；右键可直接进入今日、应用、网络、硬件、键盘记录、剪贴板、实验室或窗口标签管理。无需账号，统计留在本机。所有截图使用隔离示例数据或本机公开传感器读数，不读取你的键盘记录、窗口或剪贴板。

`--pond-snapshots` 当前生成 **82 张**独立样本，覆盖 276/356 pt、日间/深海、Mac/Windows 键盘布局、空记录状态、近 60 天内的活动/网络子页、键盘记录五子页（含键帽里程碑）、硬件五子页（含 276 pt 内核/屏幕/点击）、电池页（使用电池 / 插电两种状态）、组件中心、实验室三子页、新手设置向导与权限总览以及桌面卡片。演示 GIF 从这些示例界面帧合成，不是屏幕录像：

<details>
<summary>播放当前源码演示 GIF / Play the current-source demo</summary>

<img src="screenshots/demo-current.gif" width="400" alt="当前源码：电池、硬件内核/屏幕、键盘记录、组件中心、实验室与桌面卡">

</details>

<details>
<summary>用机、工作应用与菜单栏网速演示 / Mac Insights</summary>

<img src="screenshots/demo-insights.gif" width="400" alt="开启记录、查看工作用时、流量和菜单栏选项">

</details>

<details>
<summary>浏览当前源码全部 82 张截图的索引 / All 82 current-source screenshots</summary>

| 主题 | 文件前缀 | 覆盖 |
| --- | --- | --- |
| 日间 / Day | `day-*` | 窄屏概览/热力图（Mac 与 Windows 布局）/空记录/成就/里程碑/报告、宽屏键盘记录、活动三子页（含窄屏）、电池（使用电池 / 插电两种状态）、硬件内核/屏幕/点击/风扇/温度（含 276 pt 内核/屏幕/点击）、新手设置与权限总览（含 276 pt）、设置、组件中心与桌面卡、实验室 Wi-Fi/窗口/截图 |
| 深海 / Deep Sea | `sea-*` | 同上全部页面与状态（含新手设置、权限总览与插电电池页），配套深色目录与设置 |

逐张文件保存在 [`screenshots/`](screenshots/)：

| 内核 · 深海 / Kernel | 屏幕 · 日间 / Screen | 点击 · 深海 / Clicks | 电池 · 日间 / Battery |
| --- | --- | --- | --- |
| ![硬件内核](screenshots/sea-hardware-kernel.png) | ![硬件屏幕](screenshots/day-hardware-screen.png) | ![硬件点击](screenshots/sea-hardware-clicks.png) | ![电池页](screenshots/day-battery.png) |

| 组件中心 · 日间 | 组件中心 · 深海 | 网络卡片 · 日间 | 电池卡片 · 深海 |
| --- | --- | --- | --- |
| ![组件中心](screenshots/day-widgets-center.png) | ![组件中心](screenshots/sea-widgets-center.png) | ![网络卡片](screenshots/day-widget.png) | ![电池卡片](screenshots/sea-widget-battery.png) |

| 实验室 Wi‑Fi · 日间 | 实验室 窗口 · 深海 | 实验室 截图 · 日间 | 实验室 截图 · 深海 |
| --- | --- | --- | --- |
| ![Wi-Fi 测点](screenshots/day-lab-wifi.png) | ![窗口标签管理](screenshots/sea-lab-windows.png) | ![截图工作台](screenshots/day-lab-screenshot.png) | ![截图工作台](screenshots/sea-lab-screenshot.png) |

| 新手设置 · 深海 | 新手设置 · 日间 | 权限总览 · 日间 | 窄屏向导 · 日间 |
| --- | --- | --- | --- |
| ![新手设置深海](screenshots/sea-onboarding.png) | ![新手设置日间](screenshots/day-onboarding.png) | ![权限总览](screenshots/day-onboarding-summary.png) | ![窄屏权限向导](screenshots/day-276-onboarding.png) |

| 活动 · 日间 | 活动 · 深海 | 窄屏硬件内核 · 深海 | 窄屏点击 · 日间 |
| --- | --- | --- | --- |
| ![今日用机](screenshots/day-insights.png) | ![今日用机](screenshots/sea-insights.png) | ![窄屏内核](screenshots/sea-276-hardware-kernel.png) | ![窄屏点击](screenshots/day-276-hardware-clicks.png) |

| 窄屏 Mac 热力图 · 日间 | 窄屏 Windows 热力图 · 日间 | 窄屏概览 · 深海 | 宽屏键盘记录 · 深海 |
| --- | --- | --- | --- |
| ![日间 Mac 热力图](screenshots/day-276-heatmap.png) | ![日间 Windows 热力图](screenshots/day-276-heatmap-win.png) | ![深海概览](screenshots/sea-276-overview.png) | ![深海宽屏键盘记录](screenshots/sea-356-overview.png) |

</details>

## 从源码构建

需要 macOS 13+ 构建机、Swift 5.9 或更新版本（Xcode 16.4 或 Command Line Tools）、Python 3 及 `rsvg-convert`（Homebrew 的 `librsvg` 提供）。`build.sh` 默认按当前 Mac 架构编译；可用 `CAIYU_ARCH` 和 `CAIYU_OUT_DIR` 指定目标架构与输出目录，用本地 ad-hoc 签名。运行时不依赖这些构建工具。

```bash
# 当前架构（默认）
bash build.sh

# 分架构构建（0.9.0 发布方式）：Apple Silicon 与 Intel
CAIYU_ARCH=arm64  CAIYU_OUT_DIR="$PWD/build/arm64"  bash build.sh
CAIYU_ARCH=x86_64 CAIYU_OUT_DIR="$PWD/build/x86_64" bash build.sh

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

`--check` 执行模型断言（含硬件/电池/适配器功率说明、内核格式、Wi‑Fi、窗口回滚、截图/OCR 解析、组件 v2→v3 迁移/吸附、权限向导状态机与持久化、菜单栏固定宽度与后台监听）并输出 `build/` 下的诊断图；Intel 版（x86_64）在 Apple Silicon 上可用 `arch -x86_64 build/x86_64/菜鱼\ Mac\ 小助手.app/Contents/MacOS/Caiyu --check` 通过 Rosetta 2 复验；`--pond-snapshots` 在 `screenshots/` 生成隔离样本。涉及窗口焦点的 `--pond-ui-check` 需当前会话可聚焦。可用 `tools/soak.sh 7200 build/soak-final` 对已构建程序做 2 小时连续隔离回归，记录起止时间、提交和二进制 SHA-256。

```bash
xcrun swiftc -O tools/slideshow.swift -o build/slideshow
./build/slideshow screenshots screenshots/demo-current.gif current
./build/slideshow screenshots screenshots/demo-insights.gif insights
```

SwiftUI 负责面板界面，AppKit 管理菜单栏、桌面卡片和钉图浮窗；源码在 [`Sources/`](Sources/)，临时风扇控制助手在 [`Helper/`](Helper/)。历史版本见 [GitHub Releases][releases]。

## 权限与数据

- **新手设置 / 权限向导**：首次启动（或从旧版升级后首次进入）自动打开一次，之后可随时从设置或右键菜单打开。进入向导时只调用只读预检，不会弹系统权限提示；只有点击「申请」才调用对应系统 API 或打开对应设置面板。四项权限全部可选：输入监控、辅助功能、屏幕录制、通知；不授权不影响电池、硬件、活动、剪贴板、桌面组件等核心功能。已申请过的项目记在本机偏好键中，仅用于把「待申请」显示为「未授权」；总览与每项状态会自动刷新。
- **键盘记录 / 输入监控**：在 Mac 上统计键位计数、按小时汇总、活跃天数和解锁记录；不保存输入文本、顺序、每次敲击的时间戳或应用名称。系统安全输入开启时不计数。在支持输入监控的 macOS 上使用被动会话级 `CGEvent.tap`（只监听、不拦截），关闭面板或应用在后台时仍统计；系统因超时/用户输入禁用 tap 时自动恢复，唤醒或回到应用时复查。每日明细保留最近 7 个自然日，累计统计留在本机；你随时可以暂停或清空。
- **硬件与内核**：逐核负载来自内核计数，P/E 标签只按 IORegistry 实测映射；内核态/用户态来自 CPU tick 差，load average 来自 `getloadavg`，内存来自 `host_statistics64`，交换空间来自 `vm.swapusage`，热状态来自系统 `thermalState`；只在对应硬件子页打开且面板可见时刷新，不读进程内容。亮度时间流在应用运行期间每 60 秒和进入屏幕子页时采样，存亮度百分比与时间（最多 24 小时 / 512 点），变化即刻记录、平稳每 5 分钟留点，存档读不懂时暂停写入不覆盖；点击计数每 5 秒按系统累计计数器增量写入本机 14 天账本，首次只建基线，不记录位置、应用或目标。实时帧率是 `CVDisplayLink` 的显示刷新回调估算，不是单个 App/游戏的渲染帧率。
- **窗口管理 / 辅助功能**：只有点「读取窗口」才读取其他常规应用的窗口标题、位置、最小化状态和前方顺序。窗口标题和列表只保留在内存，离开实验室窗口页或关闭面板即清空，不写历史、不导出、不自动关闭或休眠窗口；恢复位置只在进程内存保留 AX 引用和原始坐标。没有辅助功能权限时显示说明，不影响其他页面。充电上限调整也只在主动操作时使用辅助功能。
- **截图、剪贴板与 OCR**：剪贴板文本默认开启，最近 50 条与置顶只存内存，退出即清；会跳过标有密码管理器、敏感、临时等已知标记的内容，**未标记的敏感文本仍可能被记录**。剪贴板图片不会自动捕获，只在点「读取剪贴板图片」时读取并跳过敏感标记，限 30 MB/12000 px。区域截图由系统交互截屏工具提供（可能需要屏幕录制权限），只写一个立即删除的临时文件；取消或失败不复制/钉上一张。钉图最多 5 张、只在内存；OCR 用本机 Vision（中/英），识别文字可显式复制，但不会进入被动剪贴板文本历史。文件架仍是候选，本版未实现。
- **电脑活动 / 默认关闭**：从开启起按日统计前台应用名称、标识、活跃秒数与进入前台的次数。连续 5 分钟无输入后计为空闲，息屏和睡眠不计。开屏指屏幕唤醒，不是解锁。活动统计不读窗口标题、网页地址或输入内容，不依赖键盘记录权限。
- **工作标记**：仅将标记的应用标识保存为本机偏好，直至取消或清除数据。工作用时按当前标记计算，浏览器等混用应用无法区分具体工作内容。
- **网络与 Wi‑Fi**：按日累计可用网卡收发字节、采样峰值和 macOS 路径断连（默认关闭，最多 30 天）；流量可能含局域网传输，零流量不等于断网，不检测互联网延迟/丢包；断网通知仅在路径从可用变为不可用时触发。Wi‑Fi 实验室只读取当前连接 RSSI/信道/协商速率，不扫描周围网络、不读热点名称/BSSID；位置标签、最多 200 个测点 / 24 个位置和校准值只存本机；距离是对数模型粗估，单点不能定方向。
- **电池与温度**：电池净功率 = 电池电压 × 电流（保留真实 0 W），健康度优先用满充容量 ÷ 设计容量，预计时间优先采用系统 `TimeRemaining`，否则用容量 ÷ 电流粗估并标注；电源适配器显示充电器标称功率与协商档位上限（电压 × 电流，例如 20 V × 3.35 A ≈ 67 W），它们只是供电上限，不是墙插实时输入功率；macOS 不公开实时输入功率。温度只显示本次实测存在且可读的传感器，Apple Silicon 的 `PMU tdie*`/`PMU2 tdie*` 映射为 CPU/SoC 晶粒测点，不混入板温/校准参考；没有独立 GPU 或键盘测温点就隐藏对应卡片。机内温度不代表键盘或皮肤温度。
- **保留与导出**：活动和网络历史独立开关，最多 30 个自然日。可在设置里导出 JSON 或清除，导出不含工作标记、Wi‑Fi 测点、实时曲线和窗口信息。无法识别的活动存档会暂停写入，可先另存原档再决定是否清除。详见[设计取舍与统计口径](docs/caiyu/INSIGHTS.md)与[调研笔记](docs/caiyu/RESEARCH.md)。

备份和周报由你主动导出，包含汇总统计，不含输入文本。发布或提交问题时，建议先检查截图、剪贴板内容和统计是否愿意公开。[反馈问题][issues]

## English

Caiyu Mac Assistant keeps battery health and power estimates, hardware/kernel monitoring, a keyboard record, clipboard history, desktop cards, optional app activity, and a local tool lab within reach of your menu bar. No account, telemetry, cloud sync, or third-party runtime dependencies; the core app works offline.

**Install and open.** Choose the [Apple Silicon DMG][dmg-arm64] / [ZIP][zip-arm64] or the [Intel DMG][dmg-intel] / [ZIP][zip-intel]. **Both require macOS 13 Ventura or later**; Apple Silicon builds cover M1 and later, and the Intel build targets 64-bit x86_64 Macs that can run Ventura. There is no Windows app. Move the `.app` to Applications and open it: there is no Dock icon. Left-click the menu bar fish for the panel; right-click for shortcuts. If macOS blocks the ad-hoc-signed, unnotarized app, follow [Apple’s guide](https://support.apple.com/102445) after confirming it came from this repository. The Intel build was verified under Rosetta 2 on Apple Silicon (full diagnostics, 82 snapshots, UI and desktop checks); physical Intel hardware was not available for testing.

**What’s new in 0.9.0.** The battery page now explains its numbers in plain language: it shows 「未接电源 · 当前由电池供电」 when unplugged and 「67 W · 额定功率 · 非实时耗电」 when plugged in, with a 「功率怎么算」 block explaining battery net power (voltage × current, positive into battery) versus charger rated/negotiated ceiling (20 V × 3.35 A ≈ 67 W, only a maximum — never real wall-side draw; macOS does not expose that). The keyboard log now syncs permission changes when returning from System Settings or the permission wizard, resumes a previously requested start, counts Caps Lock consistently, and drops the old fish/aquarium skin: the summary and desktop card use a keycap motif, "图鉴" became "里程碑" with keycap badges, "进化" became "阶段", and copy/achievements use keyboard-recording language while keeping stored data IDs compatible. Releases now ship separate Apple Silicon (arm64) and Intel (x86_64) DMGs/ZIPs, both requiring macOS 13 Ventura+.

**What’s new in 0.8.0.** First launch (and the first launch after upgrading from 0.7) opens a step-by-step onboarding permission wizard, also available from Settings → 新手设置与权限 and the right-click menu. It checks Input Monitoring, Accessibility, Screen Recording and Notifications one card at a time, shows a live 待申请 / 已授权 / 未授权 / 不可用 status, and adapts the primary action (request, open System Settings, or continue). Each step includes the exact System Settings path, a direct open link, re-check, skip, back and a final overview; all permissions are optional. Only read-only preflight checks run automatically; system prompts and Settings panes are opened only when you press a button. Returning from System Settings refreshes automatically, and Screen Recording notes that macOS may require relaunching the app.

**What’s new in 0.7.0.** The menu bar item now uses a fixed slot length (30 pt icon, 118 pt network) with left-aligned tabular network text, so live rates no longer shift it. “Pond” is renamed to Keyboard Log throughout the UI, menus and backups. The desktop aquarium is retired: storage moves to `desktopWidgets.v3` and drops the aquarium while preserving every other card, option and position when migrating 0.6’s v2 archive. A new Hardware page groups Kernel (per-core load with measured P/E labels, kernel/user/idle CPU split, load averages, uptime, Darwin release, wired/compressed memory, swap and thermal state), Fan, Temperature, Screen (brightness, display mode, continuous display-link FPS cadence with frame time and a 24h brightness timeline sampled every 60s with five-minute steady heartbeats), and Clicks (today, session and seven-day left/right/other click totals kept locally for 14 days). The Battery page adds health from full-charge/design capacity, battery net watts, estimated time to full or empty, and rated/negotiated adapter ceilings without pretending the adapter’s rating is live wall input. The Lab keeps Wi‑Fi spot measurements, window triage and the screenshot workbench.

**Panels and privacy.** Seven pages: Battery, Hardware (Kernel, Fan, Temperature, Screen, Clicks), Keyboard Log, Activity (Today, Apps, Network), Widgets, Clipboard and Lab (Wi‑Fi, Windows, Screenshot). Five optional desktop cards: System Resources, Network, Battery, Screen and Clock. Panels are app-managed non-key floating windows, not WidgetKit widgets. Keyboard logging uses Input Monitoring only and stores aggregates (seven days of daily detail plus lifetime locally), never typed text, input order, per-event timestamps or app names; Secure Input and key repeats are skipped. Window titles exist only in memory while the page is open, and window restore data stays in process memory. Region screenshots use the system interactive screenshot tool (Screen Recording permission may be required), write a temporary file that is removed immediately, and never paste the previous image on cancel. Clipboard text history (50 items plus pins) stays in memory; unmarked sensitive text may still be captured. Clipboard images and OCR only run on explicit button presses and stay in memory; OCR text does not enter the text history. Activity, network history and network-loss alerts are opt-in, kept locally for up to 30 days. Accessibility is used for the window lab only after you click Read Windows, and for charge-limit changes when you explicitly adjust them. Hardware sampling runs only while the relevant page is visible. Live FPS is display-link cadence, not per-app rendering FPS. Temperature cards exist only for readings actually available on the current Mac; battery net watts come from voltage × current, while adapter power is a rated/negotiated ceiling, not live input power. Fan control depends on hardware; there is no fan control on fanless Macs.

**Build or get help.** Install Xcode Command Line Tools (Swift 5.9+), Python 3 and `rsvg-convert` (`librsvg`), then run the [build and self-check commands](#从源码构建). The 82 isolated screenshots and demo GIFs of the current source are in the gallery above; use `tools/soak.sh 7200 build/soak-final` for the two-hour isolated regression. Back up keyboard records from Settings before moving to another Mac; restore merges statistics. Before removing the app, turn off launch at login, quit it and revoke any permissions you no longer need. Read the [release notes][release], [product research](docs/caiyu/RESEARCH.md), the [illustrated project story][blog] (Chinese), or [file an issue][issues].

## License

[MIT](LICENSE) © 2026 cykx-ok

[dmg-arm64]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.9.0/CaiyuAssistant-0.9.0-arm64.dmg
[zip-arm64]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.9.0/CaiyuAssistant-0.9.0-arm64.zip
[dmg-intel]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.9.0/CaiyuAssistant-0.9.0-intel.dmg
[zip-intel]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.9.0/CaiyuAssistant-0.9.0-intel.zip
[release]: https://github.com/cykx-ok/caiyu-mac/releases/tag/v0.9.0
[releases]: https://github.com/cykx-ok/caiyu-mac/releases
[blog]: https://cykx-ok.github.io/posts/10/
[issues]: https://github.com/cykx-ok/caiyu-mac/issues
