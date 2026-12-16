**[▶ 打开菜鱼 Mac 小助手全屏导览 · 36 项功能](https://cykx-ok.github.io/?tour=caiyu-mac#lab)**　无需安装，点击菜单即可切换画面。

[![菜鱼 Mac 小助手功能预览，点击进入全屏导览](screenshots/github-tour.jpg)](https://cykx-ok.github.io/?tour=caiyu-mac#lab)

<p align="center"><img src="images/cy-c-tide-v1.png" width="88" alt="潮汐 C · 菜鱼 Mac 小助手"></p>
<h1 align="center">菜鱼 Mac 小助手 · Caiyu Mac Assistant</h1>
<p align="center">找回刚复制的文字，看懂电池、风扇、硬件与键盘节奏，顺手打理桌面组件、窗口、截图和拥挤的菜单栏。<br>
A local-first Mac menu bar companion for battery and fan control, hardware insight, keyboard records, clipboard history, app time, desktop cards, window switching and a focused tool collection.</p>
<p align="center">macOS 13+（Ventura 及以上） · Apple 芯片 / Intel · SwiftUI + AppKit · MIT</p>

[![版本](https://img.shields.io/github/v/release/cykx-ok/caiyu-mac?label=version&color=168078)](https://github.com/cykx-ok/caiyu-mac/releases)
[![平台](https://img.shields.io/badge/macOS-13%2B-10334c)](#下载与上手)
[![芯片](https://img.shields.io/badge/chip-Apple%20Silicon%20%26%20Intel-5b5bd6)](#下载与上手)
[![许可](https://img.shields.io/github/license/cykx-ok/caiyu-mac?color=168078)](LICENSE)

**[下载 Apple Silicon 版][dmg-arm64] · [Intel 版][dmg-intel] · [从源码构建](#从源码构建)** · [发布说明][release] · [图文博客][blog] · [English](#english)

[安装](#下载与上手) · [0.10.0 新功能](#0100-有什么新东西) · [功能](#十一个页面五个桌面组件) · [隐私](#权限与数据) · [截图](#截图与演示) · [源码](#从源码构建)

## 下载与上手

| 芯片 | 下载 | 系统要求 |
| --- | --- | --- |
| Apple Silicon（M1 / M2 / M3 / M4…） | [v0.10.0 ARM64 DMG][dmg-arm64] · [ZIP][zip-arm64] | macOS 13 Ventura 及以上 |
| Intel（x86_64） | [v0.10.0 Intel DMG][dmg-intel] · [ZIP][zip-intel] | macOS 13 Ventura 及以上（Intel 机型需能升级到 Ventura） |

1. 在左上角苹果菜单 →「关于本机」确认芯片：Apple M… 选 **Apple Silicon** 包，Intel 选 **Intel** 包（仅支持 macOS，没有 Windows 版）。下载对应 DMG，把「菜鱼 Mac 小助手」拖到「应用程序」；也可以下载同名 ZIP 解压后移进去。**两个版本都要求 macOS 13 Ventura 及以上**，macOS 12 及更早系统不支持；Apple Silicon 与 Intel 版不能混用。
2. 双击应用。它没有 Dock 图标：菜单栏里的小鱼图标**左键开面板、右键开快捷菜单**。首次打开如遇未验证开发者提示，这是未做 Apple 公证的 ad-hoc 签名包。确认来自本仓库的 Release 后，按 [Apple 的说明](https://support.apple.com/102445)在「系统设置 → 隐私与安全性」单独允许打开；无需关闭系统保护。
3. **新手设置会首次自动弹出**：一张卡检查一项权限（输入监控、辅助功能、屏幕录制、通知），逐项点击申请或跳过；之后可在「设置 → 新手设置与权限 → 打开向导」或右键菜单「新手设置与权限…」重新打开。全部权限可选，不授权也能使用电池、风扇信息、硬件、活动、剪贴板与桌面组件。
4. **默认开关**：键盘监听（授予输入监控后开始计数）、用机记录、网络历史、断网提示与剪贴板历史默认开启；桌面组件默认全关；菜单栏图标整理默认关闭，避免首次启动就改变菜单栏。想用顶部「窗口」页、快速切换面板或菜单栏图标整理时，按提示到「系统设置 → 隐私与安全性 → 辅助功能」授权；「截图」页与 `⌥⌘4` 全局快捷键会调用系统交互截屏，如系统提示需要屏幕录制权限，可按系统设置授权后再试。
5. 升级时先退出旧版，然后用对应芯片的新 App 替换「应用程序」里的副本，旧统计和偏好会保留。升级前可在「设置 → 键盘记录数据」导出 JSON；恢复会合并记录，不覆盖已有进度。0.7.0 起已下线「桌面鱼缸」并从组件归档中移除，其余桌面组件偏好与位置保留。要卸载，先关闭开机启动、退出应用，再移除 App，并按需撤销系统权限。

## 0.10.0 有什么新东西

- **菜单栏图标整理**：菜单栏不再被一堆图标撑满。新增「菜单栏」一级页面，扫描正在显示菜单栏图标的应用并按应用勾选隐藏；macOS 27 通过系统原生可见性允许列表隐藏，macOS 26 及更早自动改用「箭头 + 分隔线」回退。需在 `/Applications` 运行并授予辅助功能权限；关闭整理、展开隐藏区或退出菜鱼会立即恢复全部图标。支持箭头状态项（左键收起 / 展开，右键管理）、`⌥⌘M` 全局快捷键、5 / 15 / 30 秒自动收起与启动自动收起。系统时钟、Wi‑Fi、控制中心等系统项保持显示。
- **顶部导航升级为 6×2 十二格**：11 个功能页（电池、风扇、硬件、键盘记录、活动、剪贴板、组件、窗口、截图、Wi‑Fi、菜单栏）加「设置」入口一屏直达；`⌘1`–`⌘0` 保持前十个页面，`⌘⇧B` 打开菜单栏整理，设置用 `⌘,`。
- **风扇升为一级页面**：与电池、硬件同级。显示多风扇实时转速、区间、系统 / 手动模式与趋势；管理员授权一次后可手动调速（安静 / 均衡 / 强劲 / 最高或滑块），睡眠、退出应用或机身过热时自动恢复系统调速。
- **窗口页打开即自动读取**：点击顶部「窗口」按钮后自动列出所有常规窗口，无需先点「读取」；每行显示所属应用的实时 CPU 与内存徽标，停留时每 2 秒刷新资源、每 6 秒检查窗口变化。没有辅助功能权限时每 2 秒复查，授权后自动开始。
- **快速切换与全景调度台 2.0**：`⌥Tab` 切换面板支持 `⌘A` 只看当前应用、`⌘W` 关闭选中窗口；`⌥Space` 全景调度台新增网格 / 列表双视图、按应用分组、当前应用过滤、右键窗口操作、键盘贴靠（`⌘←/→/↑/↓`）、单窗口关闭（`⌘W`，不提供批量关闭）、选中项自动滚动与布局偏好记忆。右侧并排应用 / 进程 CPU 与内存排行，顶部显示 CPU、内存、网络、磁盘、电池 / 风扇、窗口数六块实时指标与短曲线。
- **动效与体验打磨**：背景水纹缓慢起伏、星光错落闪烁，标题栏小鱼轻轻浮动；页面切换加入轻微位移淡入，主题切换平滑过渡，进度条与悬停反馈更柔和；全应用统一遵循系统「减弱动态效果」，开启后全部装饰动效停在静帧，快照也保持确定画面。
- **截图工作台 2×2 操作区**：区域截图、窗口截图、全屏截图、剪贴板图片显式读取；支持钉桌面（最多 5 张，只在内存）、复制和本机 Vision OCR。全局快捷键 `⌥⌘4` 默认执行区域截图并自动钉到桌面。
- **活动与网络默认记录**：首次安装默认开启用机记录、网络历史与断网提示；今日 / 应用 / 网络三子页，可在设置中暂停、导出或清除。网络页新增短时曲线、采样峰值、断连记录与 Wi‑Fi 信号；活动页的系统资源卡带 CPU / 内存近 1 分钟曲线和全景调度台入口。
- **双架构发布**：GitHub Release 同时提供 **Apple Silicon（arm64）** 与 **Intel（x86_64）** 的 DMG 和 ZIP，要求 **macOS 13 Ventura 及以上**。本版两个架构都通过完整 `--check` 与 90 张隔离快照自检；Intel 版在 Apple Silicon 上用 Rosetta 2 验证，未在实体 Intel 硬件上实测。

## 上一版 0.9.0

- 电池页把「电池净功率」和「电源适配器功率」分开说明：净功率 = 电压 × 电流；适配器只显示标称与协商档位上限，不冒充墙插实时输入功率。
- 键盘记录修复授权返回后需再点一次、Caps Lock 只记一半次数；「图鉴」改为「里程碑」，「进化」改为「阶段」，统一键帽视觉。
- 首次启动加入新手设置权限向导（输入监控、辅助功能、屏幕录制、通知），也可从设置或右键菜单重开。
- 开始提供 Apple Silicon 与 Intel 分开命名的安装包。

## 十一个页面，五个桌面组件

| 页面 | 能做什么 |
| --- | --- |
| 全景调度台（`⌥Space`） | 全屏浮层，不是顶部标签：左侧当前窗口网格 / 列表双视图（标题、屏幕尺寸、所属应用 CPU / 内存、前台 / 已收起），支持按应用分组、当前应用过滤、右键贴靠 / 关闭、点击或回车跳转、最小化 / 恢复；右侧应用与进程 CPU / 内存排行及活动监视器入口；顶部六块实时资源与短曲线，支持搜索、排序、偏好记忆与键盘导航。 |
| 电池 | 电量、充放状态、健康度、容量、循环次数、电池净功率、预计续航 / 充满、电源适配器（标称功率与协商档位上限，非实时功耗）和养护建议；系统支持充电上限时可选 80%–100% 五档。 |
| 风扇 | 多风扇实时转速、区间与系统 / 手动模式、趋势；管理员授权一次后可持续手动调速，支持恢复自动，睡眠、退出或过热时自动恢复系统调速；无风扇机型显示说明。 |
| 硬件 | 子页：**内核**（逐核 P/E 负载、内核态 / 用户态 / 空闲、load average、uptime、Darwin、常驻 / 压缩内存、swap、热状态）、**温度**（只显示可读测点）、**屏幕**（亮度、刷新率、实时帧率、亮度时间流）、**点击**（今日 / 会话 / 近 7 天左右键）。 |
| 键盘记录 | 累计阶段、Mac / Windows 键盘热力图、17 项成就、14 个键帽里程碑和可分享周报图片。Windows 只是热力图键盘布局选项，不是 Windows 版应用；关闭面板后后台统计继续。 |
| 活动 | 子页：今日（活跃、空闲、开屏、应用切换与资源、CPU / 内存近 1 分钟曲线与全景调度台入口）、应用（1 / 7 / 30 天、用时 / 切换排行、工作标记）、网络（实时曲线、峰值、断连、Wi‑Fi 信号）。 |
| 组件 | **我的组件 / 探索模板**：原生预览、二级选项、模板非破坏补齐、全部开关与位置复位。 |
| 剪贴板 | 最近 50 条文本历史；搜索高亮（含来源应用）、匹配计数、来源应用胶囊、置顶、复制回系统剪贴板、删除或清空。文本历史与来源只在内存。 |
| 窗口 | 点击即自动读取窗口（每 2 秒刷新 CPU / 内存、每 6 秒检查变化），每行显示应用、标题、屏幕尺寸与所属应用 CPU / 内存徽标；搜索（`app:`/`title:`/排除/正则）、切换、单窗口四档贴靠（左 / 右半屏、最大化、居中）、双窗口并排及失败回滚、临时收起、跨屏恢复；切换面板支持 `⌥Tab` 呼出、上下选择、回车切换、`⌘W` 关闭、直接输入筛选、`⌘A` 仅当前应用、`⌥⇧Tab` 反向。 |
| 截图 | 区域截图、窗口截图、全屏截图、剪贴板图片显式读取、钉桌面、复制、本机 OCR；可设置全局快捷键（默认 `⌥⌘4`），区域截图自动钉到桌面。 |
| Wi‑Fi | 位置测点、校准、距离粗估；只读当前连接 RSSI / 信道 / 协商速率，不读热点名称。 |
| 菜单栏 | 菜单栏图标整理：macOS 27 原生可见性隐藏（需位于 `/Applications` 且授予辅助功能）或旧系统分隔线回退；勾选隐藏名单、箭头状态项、右键管理、`⌥⌘M` 快捷键、5 / 15 / 30 秒自动收起与启动自动收起；系统图标保持显示。 |

桌面组件是应用管理的非 key 浮动小窗，不是系统小组件库里的 WidgetKit 组件；应用退出后不显示。「设置」集中管理外观主题、菜单栏左键行为、四项全局快捷键、新手设置与权限、活动 / 网络记录、键盘记录数据导出与清除。

| 组件 | 一眼能看到什么 |
| --- | --- |
| 系统资源 | CPU、内存、磁盘占用、负载提示；可选底部网络上下行与电量。 |
| 网络 | 当前路径、实时下载 / 上传速率与近 2 分钟趋势；可只显示下载。 |
| 电池 | 电量、电池净功率、电源适配器；可显示健康度、循环与容量。 |
| 屏幕 | 屏幕亮度、刷新率；可显示今日活跃时长（需开启用机统计）。 |
| 时钟 | 大号时间、日期、可选时段问候与今日进度环，每 30 秒更新。 |

**组件默认与升级规则**：全新安装默认全部关闭，按需在「组件」页开启。0.5 → 0.6 升级只保留原先选择过的系统资源 / 时钟，不自动打开新卡；0.6 → 0.7 从 `desktopWidgets.v2` 迁移到 `desktopWidgets.v3`，保留其余已选卡片和全部卡片选项，过滤已下线的鱼缸。拖到屏幕边缘会吸附（22 pt 内），位置自动记住；收起不会丢位置；「重置位置」回到屏幕右上 / 左上两列默认排列。只开时钟等非监控卡并收起面板时，不跑 CPU / 内存 / 磁盘的 2 秒采样；网络卡开启时需要实时网络计数。系统开启「减少动态效果」时装饰动效显示静帧。

**键盘怎么记？** 一次有效敲击计一次；长按产生的重复键不计，系统安全输入开启时不计。阶段、成就和里程碑按累计记录解锁，休息不掉级。键盘记录和热力图可按今日、近 7 天或累计回看；键位画像只描述按键分布，不推断左右手或输入错误。桌面不提供键盘统计卡。

| 面板内快捷键 / Panel shortcut | 操作 / Action |
| --- | --- |
| `⌘1`–`⌘0` | 电池 · 风扇 · 硬件 · 键盘记录 · 活动 · 剪贴板 · 组件 · 窗口 · 截图 · Wi‑Fi |
| `⌘⇧B` | 菜单栏图标整理 / Menu bar icon organizer |
| `⌘,` · `⌘D` · `⌘Q` | 设置 · 切主题 · 退出 / Settings · Theme · Quit |
| `⌘⇧K` | 键盘记录页开启或暂停统计 / Start or pause keyboard tracking |
| `⌘F` | 组件中心搜索组件或模板 / Focus Widget Center search |
| `Return` | 剪贴板搜索框复制第一条；组件 / 窗口搜索切换或打开第一条；权限向导执行主操作 |
| 方向键 / `Tab` | 窗口列表移动选择与聚焦按钮 |
| `⌥Tab` · `⌥⇧Tab`（可改） | 全局呼出快速切换窗口面板 · 反向选择 |
| `⌥Space`（可改） | 全局打开全屏全景调度台 |
| `⌥⌘4`（可改） | 全局区域截图并自动钉到桌面 |
| `⌥⌘M`（可改） | 全局收起 / 展开菜单栏隐藏区（需先启用整理） |
| `⌘A`（切换面板 / 全景内） | 只看当前前台应用的窗口 |
| `⌘W`（切换面板 / 全景内） | 关闭当前选中的单个窗口 |
| `M` · `⌘R` · `Esc`（全景内） | 最小化 / 恢复 · 刷新窗口与资源 · 关闭全景返回 |
| `⌘1` / `⌘2`（全景内） | 切换网格 / 列表视图 |
| `⌘←` `⌘→` `⌘↑` `⌘↓`（全景内） | 把选中窗口贴到左半屏 / 右半屏 / 最大化 / 居中 |
| `Tab`（全景内） | 切换右侧应用 / 进程排行 |

## 截图与演示

<p align="center"><img src="screenshots/day-onboarding.png" width="31%" alt="新手设置：权限向导日间主题"> <img src="screenshots/sea-battery.png" width="31%" alt="电池页：使用电池时的净功率与未接电源"> <img src="screenshots/day-battery-plugged.png" width="31%" alt="电池页：插电时的电源适配器与功率怎么算"></p>

<p align="center"><img src="screenshots/day-fan.png" width="31%" alt="风扇页：实时转速、温度与手动调速"> <img src="screenshots/sea-hardware-kernel.png" width="31%" alt="硬件内核页：逐核负载、内核态与用户态、负载与内存"> <img src="screenshots/day-hardware-screen.png" width="31%" alt="硬件屏幕页：亮度、实时帧率与亮度时间流"></p>

<p align="center"><img src="screenshots/sea-356-overview.png" width="31%" alt="键盘记录概览：键帽图案与阶段"> <img src="screenshots/day-clipboard.png" width="31%" alt="剪贴板历史：置顶、搜索与来源应用"> <img src="screenshots/sea-widgets-center.png" width="31%" alt="组件中心原生预览与模板"></p>

<p align="center"><img src="screenshots/day-lab-windows.png" width="31%" alt="窗口页：进入即自动读取窗口并显示 CPU / 内存徽标"> <img src="screenshots/day-lab-wifi.png" width="31%" alt="Wi‑Fi 测点与距离粗估"> <img src="screenshots/sea-lab-screenshot.png" width="31%" alt="截图工作台多模式与本机 OCR"></p>

<p align="center"><img src="screenshots/day-menubar.png" width="31%" alt="菜单栏图标整理 · 日间"> <img src="screenshots/sea-menubar.png" width="31%" alt="菜单栏图标整理 · 深海"> <img src="screenshots/sea-widget-battery.png" width="31%" alt="电池卡片净功率与电源适配器"></p>

<p align="center"><img src="screenshots/day-command-center.png" width="49%" alt="全景调度台 · 日间：窗口网格与资源排行"> <img src="screenshots/sea-command-center.png" width="49%" alt="全景调度台 · 深海：窗口网格与资源排行"></p>
<p align="center"><img src="screenshots/day-command-center-list.png" width="49%" alt="全景调度台 · 日间列表：按应用分组与 CPU / 内存"> <img src="screenshots/sea-command-center-list.png" width="49%" alt="全景调度台 · 深海列表：按应用分组与 CPU / 内存"></p>

左键点菜单栏小鱼打开面板，`⌘1`–`⌘0` 切换前十个页面，`⌘⇧B` 打开「菜单栏」整理页，顶部两行六列栅格容纳全部 11 个一级页面与「设置」入口；右键可直接进入今日、应用、网络、硬件、风扇、键盘记录、剪贴板、窗口、截图、Wi‑Fi 或菜单栏图标管理。无需账号，统计留在本机。所有截图使用隔离示例数据或本机公开传感器读数，不读取你的键盘记录、窗口或剪贴板。

`--pond-snapshots` 当前生成 **90 张**独立样本，覆盖 276 / 356 pt、日间 / 深海、Mac / Windows 键盘布局、空记录状态、活动 / 网络子页、键盘记录五子页、硬件四子页、独立风扇页、电池页（使用电池 / 插电两种状态）、组件中心、窗口 / 截图 / Wi‑Fi 三个独立页、剪贴板页、菜单栏图标整理页、日间 / 深海全景调度台（网格与按应用分组列表）、新手设置向导与权限总览以及桌面卡片。演示 GIF 从这些示例界面帧合成，不是屏幕录像：

<details>
<summary>播放当前源码演示 GIF / Play the current-source demo</summary>

<img src="screenshots/demo-current.gif" width="400" alt="菜鱼 Mac 小助手 0.10.0 演示：电池、风扇、键盘记录、剪贴板、窗口、组件、菜单栏整理与全景调度台">

</details>

<details>
<summary>浏览当前源码全部 90 张截图的索引 / All 90 current-source screenshots</summary>

| 主题 | 文件前缀 | 覆盖 |
| --- | --- | --- |
| 日间 / Day | `day-*` | 窄屏概览 / 热力图（Mac 与 Windows 布局）/ 空记录 / 成就 / 里程碑 / 报告、宽屏键盘记录、活动三子页、电池（使用电池 / 插电）、风扇页、硬件内核 / 屏幕 / 点击 / 温度、全景调度台（网格与列表）、剪贴板、菜单栏图标整理、新手设置与权限总览、设置、组件中心与桌面卡、Wi‑Fi / 窗口 / 截图 |
| 深海 / Deep Sea | `sea-*` | 同上全部页面与状态（含插电电池页、菜单栏整理、剪贴板与全景双视图） |

逐张文件保存在 [`screenshots/`](screenshots/)：

| 内核 · 深海 / Kernel | 屏幕 · 日间 / Screen | 点击 · 深海 / Clicks | 电池 · 日间 / Battery |
| --- | --- | --- | --- |
| ![硬件内核](screenshots/sea-hardware-kernel.png) | ![硬件屏幕](screenshots/day-hardware-screen.png) | ![硬件点击](screenshots/sea-hardware-clicks.png) | ![电池页](screenshots/day-battery.png) |

| 组件中心 · 日间 | 组件中心 · 深海 | 网络卡片 · 日间 | 电池卡片 · 深海 |
| --- | --- | --- | --- |
| ![组件中心](screenshots/day-widgets-center.png) | ![组件中心](screenshots/sea-widgets-center.png) | ![网络卡片](screenshots/day-widget.png) | ![电池卡片](screenshots/sea-widget-battery.png) |

| Wi‑Fi · 日间 | 窗口 · 深海 | 截图 · 日间 | 风扇 · 深海 |
| --- | --- | --- | --- |
| ![Wi-Fi 测点](screenshots/day-lab-wifi.png) | ![窗口自动读取](screenshots/sea-lab-windows.png) | ![截图工作台](screenshots/day-lab-screenshot.png) | ![风扇页](screenshots/sea-fan.png) |

| 菜单栏整理 · 日间 | 菜单栏整理 · 深海 | 剪贴板 · 日间 | 剪贴板 · 深海 |
| --- | --- | --- | --- |
| ![菜单栏整理日间](screenshots/day-menubar.png) | ![菜单栏整理深海](screenshots/sea-menubar.png) | ![剪贴板日间](screenshots/day-clipboard.png) | ![剪贴板深海](screenshots/sea-clipboard.png) |

| 新手设置 · 日间 | 新手设置 · 深海 | 权限总览 · 日间 | 窄屏向导 · 日间 |
| --- | --- | --- | --- |
| ![新手设置日间](screenshots/day-onboarding.png) | ![新手设置深海](screenshots/sea-onboarding.png) | ![权限总览](screenshots/day-onboarding-summary.png) | ![窄屏权限向导](screenshots/day-276-onboarding.png) |

| 活动 · 日间 | 活动 · 深海 | 设置 · 日间 | 设置 · 深海 |
| --- | --- | --- | --- |
| ![今日用机](screenshots/day-insights.png) | ![今日用机](screenshots/sea-insights.png) | ![设置日间](screenshots/day-insights-settings.png) | ![设置深海](screenshots/sea-insights-settings.png) |

</details>

## 权限与数据

- **新手设置 / 权限向导**：首次启动（或从旧版升级后首次进入）自动打开一次，之后可随时从设置或右键菜单打开。进入向导时只调用只读预检，不会弹系统权限提示；只有点击「申请」才调用对应系统 API 或打开对应设置面板。四项权限全部可选：输入监控、辅助功能、屏幕录制、通知；不授权不影响电池、硬件、活动、剪贴板、桌面组件等核心功能。已申请过的项目记在本机偏好键中，仅用于把「待申请」显示为「未授权」；总览与每项状态会自动刷新。
- **键盘记录 / 输入监控**：在 Mac 上统计键位计数、按小时汇总、活跃天数和解锁记录；不保存输入文本、顺序、每次敲击的时间戳或应用名称。系统安全输入开启时不计数。在支持输入监控的 macOS 上使用被动会话级 `CGEvent.tap`（只监听、不拦截），关闭面板或应用在后台时仍统计；系统因超时 / 用户输入禁用 tap 时自动恢复，唤醒或回到应用时复查。每日明细保留最近 7 个自然日，累计统计留在本机；你随时可以暂停或清空。
- **硬件与内核**：逐核负载来自内核计数，P/E 标签只按 IORegistry 实测映射；内核态 / 用户态来自 CPU tick 差，load average 来自 `getloadavg`，内存来自 `host_statistics64`，交换空间来自 `vm.swapusage`，热状态来自系统 `thermalState`；只在对应硬件子页打开且面板可见时刷新，不读进程内容。亮度时间流在应用运行期间每 60 秒和进入屏幕子页时采样，存亮度百分比与时间（最多 24 小时 / 512 点），变化即刻记录、平稳每 5 分钟留点，存档读不懂时暂停写入不覆盖；点击计数每 5 秒按系统累计计数器增量写入本机 14 天账本，首次只建基线，不记录位置、应用或目标。实时帧率是 `CVDisplayLink` 的显示刷新回调估算，不是单个 App / 游戏的渲染帧率。
- **风扇调速**：读取系统 SMC 风扇转速；手动调速需要管理员授权一次，通过临时 `FanSession` 助手持续写入目标转速。系统睡眠、退出菜鱼或机身过热时恢复系统自动调速；无风扇机型不显示调速。
- **窗口管理 / 辅助功能**：打开顶部「窗口」页会自动读取其他常规应用的窗口标题、位置、最小化状态和前方顺序，停留期间每 2 秒刷新所属应用的 CPU / 内存、每 6 秒检查窗口列表变化；按快捷键呼出切换面板或打开全景调度台时同样读取，切换面板里按 `⌘W` 只关闭当前选中的单个窗口。窗口标题、列表与资源快照只保留在内存，离开窗口页、关闭快速切换面板、关闭全景调度台或收起主面板即清空，不写历史、不导出、不自动或批量关闭窗口；恢复位置只在进程内存保留 AX 引用和原始坐标。没有辅助功能权限时窗口区显示说明（授权后自动开始读取），全景调度台右侧仅保留本地进程采样，不影响其他页面。充电上限调整也只在主动操作时使用辅助功能。
- **菜单栏图标整理 / 辅助功能**：开启整理后扫描当前运行的第三方应用，读取其菜单栏是否存在图标及图标数量（`AXExtrasMenuBar`），只用于生成可隐藏名单与箭头定位；按应用整体隐藏，系统时钟 / Wi‑Fi / 控制中心等系统项保持显示。隐藏名单与已见过的菜单栏应用名称保存在本机偏好，不同步、不上传；关闭整理、展开隐藏区或退出菜鱼即恢复全部菜单栏图标。macOS 27 原生隐藏要求菜鱼位于 `/Applications` 且具备辅助功能权限，仅用 `MenuBarClientCore` 允许列表临时隐藏，不修改系统设置；收起期间系统时钟弹窗、麦克风 / 摄像头提示可能暂时不显示，且隐藏按应用粒度生效。旧系统使用分隔线推挤，由用户主动用 ⌘ 拖动图标分组。此功能只读取菜单栏图标，不读取应用窗口内容、输入内容或剪贴板。
- **进程与资源采样**：窗口页的每窗口资源徽标与全景调度台的 CPU / 内存排行，均通过本机 `libproc` 读取当前进程的 CPU 时间差与内存占用，并仅按应用聚合显示；不保存进程历史、不读取进程命令行或内容。WindowServer 等系统进程可能因系统权限不可读，全景侧栏提供活动监视器入口查看完整列表。
- **截图、剪贴板与 OCR**：剪贴板文本默认开启，最近 50 条、置顶与来源应用名只存内存，退出即清；会跳过标有密码管理器、敏感、临时等已知标记的内容，**未标记的敏感文本仍可能被记录**。剪贴板图片不会自动捕获，只在点「读取剪贴板图片」时读取并跳过敏感标记，限 30 MB / 12000 px。区域 / 窗口 / 全屏截图由系统截屏工具提供（可能需要屏幕录制权限），只写一个立即删除的临时文件；取消或失败不复制 / 钉上一张。钉图最多 5 张、只在内存；OCR 用本机 Vision（中 / 英），识别文字可显式复制，但不会进入被动剪贴板文本历史。
- **电脑活动 / 默认开启**：首次安装默认开启，可按日统计前台应用名称、标识、活跃秒数与进入前台的次数，可在设置中暂停或清除。连续 5 分钟无输入后计为空闲，息屏和睡眠不计。开屏指屏幕唤醒，不是解锁。活动统计不读窗口标题、网页地址或输入内容，不依赖键盘记录权限。
- **工作标记**：仅将标记的应用标识保存为本机偏好，直至取消或清除数据。工作用时按当前标记计算，浏览器等混用应用无法区分具体工作内容。
- **网络与 Wi‑Fi**：保存网络历史与断网提示默认开启（需允许系统通知），按日累计可用网卡收发字节、采样峰值和 macOS 路径断连（最多 30 天）；流量可能含局域网传输，零流量不等于断网，不检测互联网延迟 / 丢包；断网通知仅在路径从可用变为不可用时触发。Wi‑Fi 实验室只读取当前连接 RSSI / 信道 / 协商速率，不扫描周围网络、不读热点名称 / BSSID；位置标签、最多 200 个测点 / 24 个位置和校准值只存本机；距离是对数模型粗估，单点不能定方向。
- **电池与温度**：电池净功率 = 电池电压 × 电流（保留真实 0 W），健康度优先用满充容量 ÷ 设计容量，预计时间优先采用系统 `TimeRemaining`，否则用容量 ÷ 电流粗估并标注；电源适配器显示充电器标称功率与协商档位上限（电压 × 电流，例如 20 V × 3.35 A ≈ 67 W），它们只是供电上限，不是墙插实时输入功率；macOS 不公开实时输入功率。温度只显示本次实测存在且可读的传感器，Apple Silicon 的 `PMU tdie*`/`PMU2 tdie*` 映射为 CPU/SoC 晶粒测点，不混入板温 / 校准参考；没有独立 GPU 或键盘测温点就隐藏对应卡片。机内温度不代表键盘或皮肤温度。
- **保留与导出**：活动和网络历史独立开关，最多 30 个自然日。可在设置里导出 JSON 或清除，导出不含工作标记、Wi‑Fi 测点、实时曲线和窗口信息。无法识别的活动存档会暂停写入，可先另存原档再决定是否清除。详见[设计取舍与统计口径](docs/caiyu/INSIGHTS.md)与[调研笔记](docs/caiyu/RESEARCH.md)。

备份和周报由你主动导出，包含汇总统计，不含输入文本。发布或提交问题时，建议先检查截图、剪贴板内容和统计是否愿意公开。[反馈问题][issues]

## 从源码构建

需要 macOS 13+ 构建机、Swift 5.9 或更新版本（Xcode 16.4 或 Command Line Tools）、Python 3；`rsvg-convert`（Homebrew 的 `librsvg`）可选，没有时会自动回退到 macOS 自带的 QuickLook 渲染图标素材。`build.sh` 默认按当前 Mac 架构编译；可用 `CAIYU_ARCH` 和 `CAIYU_OUT_DIR` 指定目标架构与输出目录，用本地 ad-hoc 签名。运行时不依赖这些构建工具。

```bash
# 当前架构（默认）
bash build.sh

# 分架构构建（0.10.0 发布方式）：Apple Silicon 与 Intel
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

`--check` 执行模型断言（含硬件 / 电池 / 适配器功率说明、风扇、内核格式、Wi‑Fi、窗口回滚、截图 / OCR 解析、组件 v2→v3 迁移 / 吸附、权限向导状态机与持久化、菜单栏整理与固定宽度、后台监听）并输出 `build/` 下的诊断图；Intel 版（x86_64）在 Apple Silicon 上可用 `arch -x86_64 build/x86_64/菜鱼\ Mac\ 小助手.app/Contents/MacOS/Caiyu --check` 通过 Rosetta 2 复验；`--pond-snapshots` 在 `screenshots/` 生成隔离样本。涉及窗口焦点的 `--pond-ui-check` 需当前会话可聚焦。可用 `tools/soak.sh 7200 build/soak-final` 对已构建程序做 2 小时连续隔离回归，记录起止时间、提交和二进制 SHA-256。

```bash
xcrun swiftc -O tools/slideshow.swift -o build/slideshow
./build/slideshow screenshots screenshots/demo-current.gif current
```

SwiftUI 负责面板界面，AppKit 管理菜单栏、桌面卡片、菜单栏图标整理、切换面板、全景调度台和钉图浮窗；macOS 27 的系统可见性隐藏通过 `Sources/MenuBarVisibilityShim.m` 调用系统私有框架，旧系统自动退回公开 API 的分隔线方案。源码在 [`Sources/`](Sources/)，临时风扇控制助手在 [`Helper/`](Helper/)。历史版本见 [GitHub Releases][releases]。

## English

Caiyu Mac Assistant is a local-first macOS menu bar toolkit in a single non-Dock panel: battery health and adapter limits, a first-class fan page with optional authorized manual control, hardware/kernel/screen/click monitoring, a privacy-first keyboard record, clipboard history, five desktop cards, app and network activity, window reading and switching, a full-screen window overview, screenshot/OCR/Wi-Fi tools, and a menu bar icon organizer. No account, telemetry, cloud sync, or third-party runtime dependencies; the core works offline.

**Install and open.** Choose the [Apple Silicon DMG][dmg-arm64] / [ZIP][zip-arm64] or the [Intel DMG][dmg-intel] / [ZIP][zip-intel]. **Both require macOS 13 Ventura or later**; Apple Silicon builds cover M1 and later, and the Intel build targets 64-bit x86_64 Macs that can run Ventura. There is no Windows app. Move the `.app` to Applications and open it: there is no Dock icon. Left-click the menu bar fish for the panel; right-click for shortcuts. The builds are ad-hoc signed and not notarized; if macOS blocks the app, follow [Apple's guide](https://support.apple.com/102445) after confirming it came from this repository. The Intel build was verified under Rosetta 2 on Apple Silicon with full diagnostics and 90 snapshots; physical Intel hardware was not available for testing.

**What's new in 0.10.0.**
- **Menu bar icon organizer**: scan apps with menu bar icons and hide selected apps from a 12-tile Menu Bar page. On macOS 27 it uses the system's native visibility allow-list; macOS 26 and earlier fall back to the arrow + separator method. It requires running from `/Applications` and Accessibility permission, restores all icons when disabled/expanded/quit, and keeps system items visible. Includes a toggle arrow (left-click collapse/expand, right-click menu), global `⌥⌘M` hotkey, 5/15/30-second auto-collapse, and collapse-at-launch.
- **6×2 navigation**: eleven feature pages plus Settings — Battery, Fan, Hardware, Keyboard Log, Activity, Clipboard, Widgets, Windows, Screenshot, Wi-Fi, Menu Bar and Settings; `⌘1`–`⌘0` keep the first ten pages, `⌘⇧B` opens Menu Bar, `⌘,` opens Settings.
- **Fan page**: multi-fan live RPM, ranges, system/manual mode, history and optional admin-authorized manual control (Quiet / Balanced / Strong / Max or slider), restoring automatic mode on sleep, quit or thermal pressure.
- **Windows page reads automatically**: opening the Windows page lists regular windows with per-app CPU/memory badges, refreshing resources every 2 seconds and the window list every 6 seconds; it rechecks Accessibility every 2 seconds until granted.
- **Switcher and full-screen overview 2.0**: `⌥Tab` switcher adds `⌘A` current-app filter and `⌘W` single-window close; `⌥Space` overview has grid/list views, app grouping, current-app filter, context menus, keyboard snapping (`⌘←/→/↑/↓`), single-window close, auto-scroll and remembered layout preferences, plus app/process rankings and six live resource tiles with sparklines.
- **Motion polish**: slow wave drift, staggered sparkle twinkle, gentle brand-fish float, subtle page transitions, smooth theme switching and progress/hover feedback; everything respects Reduce Motion, which freezes decorative motion for a still frame.
- **Screenshot workbench 2×2**: region, window, full-screen and explicit clipboard-image capture, pin-to-desktop (up to 5 in memory), copy and on-device Vision OCR; `⌥⌘4` defaults to region capture with auto-pin.
- **Defaults**: keyboard tracking (after Input Monitoring), app activity, network history, network-loss alerts and clipboard history are on by default; desktop widgets and the menu bar organizer are off by default. All permissions are optional and can be granted one card at a time from the first-launch wizard.
- **Release builds**: separate arm64 and x86_64 DMGs/ZIPs, both requiring macOS 13 Ventura or later.

**Panels and privacy.** Eleven feature pages plus Settings and five optional desktop cards (System Resources, Network, Battery, Screen, Clock; app-managed floating panels, not WidgetKit widgets). Keyboard logging uses Input Monitoring only and stores aggregates (seven days of daily detail plus lifetime locally), never typed text, input order, per-event timestamps or app names; Secure Input and key repeats are skipped. Window titles exist only in memory while the page/switcher/overview is open and are cleared on close; restore data stays in process memory. The menu bar organizer reads which apps have menu bar icons; the hidden app list and seen names stay local, and system items remain visible. Clipboard text history (50 items plus pins and source app names) stays in memory; unmarked sensitive text may still be captured. Clipboard images and OCR run only on explicit button presses and stay in memory; OCR text does not enter the text history. Activity and network history are on by default, kept locally for up to 30 days, and can be paused/exported/cleared in Settings. Live FPS is display-link cadence, not per-app rendering FPS; adapter values are rated/negotiated ceilings, not live wall-side input power. Fan control depends on hardware and appears only on Macs with fans.

**Build or get help.** Install Xcode Command Line Tools (Swift 5.9+), Python 3 and optionally `rsvg-convert` (`librsvg`), then run the [build and self-check commands](#从源码构建). The 90 isolated screenshots and current-source demo GIF are in the gallery above. Back up keyboard records from Settings before moving to another Mac; restore merges statistics. Before removing the app, turn off launch at login, quit it and revoke any permissions you no longer need. Read the [release notes][release], [product research](docs/caiyu/RESEARCH.md), the [illustrated project story][blog] (Chinese), or [file an issue][issues].

## License

[MIT](LICENSE) © 2026 cykx-ok

[dmg-arm64]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.10.0/CaiyuAssistant-0.10.0-arm64.dmg
[zip-arm64]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.10.0/CaiyuAssistant-0.10.0-arm64.zip
[dmg-intel]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.10.0/CaiyuAssistant-0.10.0-intel.dmg
[zip-intel]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.10.0/CaiyuAssistant-0.10.0-intel.zip
[release]: https://github.com/cykx-ok/caiyu-mac/releases/tag/v0.10.0
[releases]: https://github.com/cykx-ok/caiyu-mac/releases
[blog]: https://cykx-ok.github.io/posts/10/
[issues]: https://github.com/cykx-ok/caiyu-mac/issues