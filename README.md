**[▶ 打开菜鱼 Mac 小助手全屏导览 · 36 项功能](https://cykx-ok.github.io/?tour=caiyu-mac#lab)**　无需安装，点击菜单即可切换画面。

[![菜鱼 Mac 小助手功能预览，点击进入全屏导览](screenshots/github-tour.jpg)](https://cykx-ok.github.io/?tour=caiyu-mac#lab)

<p align="center"><img src="images/cy-c-tide-v1.png" width="88" alt="潮汐 C · 菜鱼 Mac 小助手"></p>
<h1 align="center">菜鱼 Mac 小助手 · Caiyu Mac Assistant</h1>
<p align="center">找回刚复制的文字，看懂电池、风扇、硬件与键盘节奏，用全景调度台和命令面板直达窗口，顺手打理桌面组件、截图和拥挤的菜单栏。<br>
A local-first Mac menu bar companion for battery and fan control, hardware insight, keyboard records, clipboard history, app time, desktop cards, window switching and a focused tool collection.</p>
<p align="center">macOS 13+（Ventura 及以上） · Apple 芯片 / Intel · SwiftUI + AppKit · MIT</p>

[![版本](https://img.shields.io/github/v/release/cykx-ok/caiyu-mac?label=version&color=168078)](https://github.com/cykx-ok/caiyu-mac/releases)
[![平台](https://img.shields.io/badge/macOS-13%2B-10334c)](#下载与上手)
[![芯片](https://img.shields.io/badge/chip-Apple%20Silicon%20%26%20Intel-5b5bd6)](#下载与上手)
[![许可](https://img.shields.io/github/license/cykx-ok/caiyu-mac?color=168078)](LICENSE)

**[下载 Apple Silicon 版][dmg-arm64] · [Intel 版][dmg-intel] · [从源码构建](#从源码构建)** · [发布说明][release] · [图文博客][blog] · [English](#english)

[安装](#下载与上手) · [0.11.0 新功能](#0110-有什么新东西) · [功能](#十一个页面五个桌面组件) · [隐私](#权限与数据) · [截图](#截图与演示) · [源码](#从源码构建)

## 下载与上手

| 芯片 | 下载 | 系统要求 |
| --- | --- | --- |
| Apple Silicon（M1 / M2 / M3 / M4…） | [v0.11.0 ARM64 DMG][dmg-arm64] · [ZIP][zip-arm64] | macOS 13 Ventura 及以上 |
| Intel（x86_64） | [v0.11.0 Intel DMG][dmg-intel] · [ZIP][zip-intel] | macOS 13 Ventura 及以上（Intel 机型需能升级到 Ventura） |

1. 在左上角苹果菜单 →「关于本机」确认芯片：Apple M… 选 **Apple Silicon** 包，Intel 选 **Intel** 包（仅支持 macOS，没有 Windows 版）。下载对应 DMG，把「菜鱼 Mac 小助手」拖到「应用程序」；也可以下载同名 ZIP 解压后移进去。**两个版本都要求 macOS 13 Ventura 及以上**，macOS 12 及更早系统不支持；Apple Silicon 与 Intel 版不能混用。
2. 双击应用。它没有 Dock 图标：菜单栏里的小鱼图标**左键开面板、右键开快捷菜单**。首次打开如遇未验证开发者提示，这是未做 Apple 公证的 ad-hoc 签名包。确认来自本仓库的 Release 后，按 [Apple 的说明](https://support.apple.com/102445)在「系统设置 → 隐私与安全性」单独允许打开；无需关闭系统保护。
3. **新手设置会首次自动弹出**：一张卡检查一项权限（输入监控、辅助功能、屏幕录制、通知），逐项点击申请或跳过；之后可在「设置 → 新手设置与权限 → 打开向导」或右键菜单「新手设置与权限…」重新打开。全部权限可选，不授权也能使用电池、风扇信息、硬件、活动、剪贴板与桌面组件。
4. **默认开关**：键盘监听（授予输入监控后开始计数）、用机记录、网络历史、断网提示与剪贴板历史默认开启；桌面组件默认全关；菜单栏图标整理默认关闭，避免首次启动就改变菜单栏；剪贴板默认只留内存，AES-GCM 加密落盘需要你在「设置 → 剪贴板隐私与加密」主动开启。想用顶部「窗口」页、快速切换面板或菜单栏图标整理时，按提示到「系统设置 → 隐私与安全性 → 辅助功能」授权；「截图」页与 `⌥⌘4` 全局快捷键会调用系统交互截屏，如系统提示需要屏幕录制权限，可按系统设置授权后再试。
5. 升级时先退出旧版，然后用对应芯片的新 App 替换「应用程序」里的副本，旧统计和偏好会保留。升级前可在「设置 → 键盘记录数据」导出 JSON；恢复会合并记录，不覆盖已有进度。0.7.0 起已下线「桌面鱼缸」并从组件归档中移除，其余桌面组件偏好与位置保留。要卸载，先关闭开机启动、退出应用，再移除 App，并按需撤销系统权限。

## 0.11.0 有什么新东西

这一版围绕 33 项竞品审计清单持续推进，重点把「菜单栏不再遮住」「窗口与全景真正可操作」「所有记录与提醒有边界」做扎实；能力不靠账号与云端，仍然全量本机运行。

- **菜单栏图标管理升级**：整理页升级为 12 个子页签；支持可见 / 可展开隐藏 / 永久隐藏三分区、搜索、拖拽排序、3 个单项热键槽位、命名布局预设、电池供电自动切预设，以及「菜单栏偏挤 / 非常拥挤」预警。macOS 27 走系统原生可见性允许列表，macOS 26 及更早用箭头 + 分隔线回退；系统时钟、Wi‑Fi、控制中心不参与隐藏。
- **状态项更短**：菜单栏网速改为 292pt 双行叠放的小区域（上 ↑ 下载，下 ↓ 上传），不再拉成横条遮挡其他图标；可在整理页改为只显示图标或只显示网速。
- **全局命令面板 `⌥⌘K`**：键盘直达页面、命令、已授权菜单栏图标、剪贴板历史与片段；危险命令（清空剪贴板 / 清空历史）二次确认，失焦即关，不新增后台轮询。
- **全景调度台 3.0**：支持按需缩略预览（仅内存，关闭即清；无屏幕录制权限自动降级为图标卡）、当前桌面过滤、数字键 1–9 直达、Space 切换当前桌面、命名窗口工作区（只保存位置与尺寸，可撤销 / 跳过失效窗口）、列表缩略图与按应用 / CPU / 内存排序。点击窗口跳转后不会再把焦点抢回旧应用；搜索框可正常输入数字、空格与 M。
- **窗口与快捷切换**：新增「当前应用」「当前桌面」切换快捷键槽位与三种切换样式（列表 / 紧凑 / 双列）；全景与切换面板只做单窗关闭，不提供批量关闭；窗口标题与资源快照只在面板打开期间留在内存。
- **风扇多段温控曲线**：在手动调速之上增加四段 CPU 温度曲线与插电 / 电池预设，写入前要求管理员授权，目标值按机型最低 / 最高转速夹紧；温度过高、睡眠、退出应用仍由系统保护接管。附带诊断日志与 JSON 导出。
- **电池养护计划与健康趋势**：可选 80 / 85 / 90 / 95% 日常上限、每日定时应用（只在时间窗口内执行一次，不补跑错过的计划）、电池温度提醒与 90 天健康度趋势。只调用系统已有的充电上限能力，不自动放电、不校准、不安装后台守护。
- **剪贴板隐私与效率**：保留最近 50 条内存历史、置顶、来源应用与敏感内容过滤；新增「历史 / 片段 / 粘贴栈」分段、Snippets 片段、顺序粘贴栈（失败时只复制并提示）、隐私暂停与按应用排除。可选 AES-GCM 加密落盘，密钥存钥匙串；关闭加密时退出即清。
- **统一提醒中心**：CPU / 内存 / 磁盘 / 低电量 / 电池温度 / 热状态 / 风扇回退集中配置，支持阈值、冷却时间、安静时段、最近 80 条本地记录与测试提醒；通知权限关闭时仍记录，不联网、不发邮件。
- **截图工作台增强**：截后出现非激活预览条，可直接复制、钉图、保存、删除；支持「重复上次区域」、截后自动本机 OCR 并复制、拖拽添加打码块并在导出前压平进像素；OCR 文本不会污染被动剪贴板历史。
- **Wi‑Fi 与用机回顾**：Wi‑Fi 实验室新增当前连接健康评分（RSSI / 噪声 / SNR / 链路速率）与脱敏诊断文本导出；用机回顾加入本周输入节奏、7 日按键分布与周报 JSON 导出，不记录字符内容。
- **设置搜索、备份与诊断**：设置页顶部可搜索快捷开关；提供极简 / 均衡 / 全量场景预设、分区重置、设置 JSON 导入导出（不含历史与剪贴板）、全部历史导出与诊断包（不含窗口标题、剪贴板正文或键位明细）；手动「检查更新」只在你点击时访问 GitHub Releases。
- **自动化入口**：注册 `caiyu://battery`、`caiyu://overview`、`caiyu://menubar`、`caiyu://screenshot?action=capture` 等 12 个页面链接；新增只读 CLI `--version`、`--status`、`--json-status`、`--pages`，不输出窗口标题、SSID 或剪贴板内容。
- **双架构发布与自检**：GitHub Release 提供 Apple Silicon（arm64）与 Intel（x86_64）的 DMG / ZIP，要求 macOS 13 Ventura 及以上；两个架构均通过 `--check`、`--check --menu-only` 与 `--pond-check`，并重新生成 90 张隔离快照。

**已知边界（不夸大）**：安装包仍为 ad-hoc 本地签名、未做 Apple 公证，也未内置 Sparkle 自动更新；「检查更新」为手动点击，Homebrew Cask 模板随仓库提供但未提交官方 tap。App Intents / 快捷指令动作、完整双语界面与多显示器独立隐藏区仍是后续工作。风扇写速与充电上限取决于具体机型与 macOS 版本，不支持的机器只显示只读信息。

## 上一版 0.10.0

- 新增「菜单栏」一级页面：macOS 27 系统原生可见性隐藏、旧系统分隔线回退、箭头状态项、`⌥⌘M` 与自动收起。
- 顶部导航升级为 6×2 十二格；风扇升为与电池、硬件同级的一级页面；窗口页打开即自动读取并显示每窗口 CPU / 内存徽标；全景调度台 2.0 加入网格 / 列表双视图与快捷贴靠。
- 首次启动加入四项权限逐项向导；用机记录、网络历史、断网提示与剪贴板默认开启，桌面组件默认全关。

## 上一版 0.9.0

- 电池页把「电池净功率」和「电源适配器功率」分开说明：净功率 = 电压 × 电流；适配器只显示标称与协商档位上限，不冒充墙插实时输入功率。
- 键盘记录修复授权返回后需再点一次、Caps Lock 只记一半次数；「图鉴」改为「里程碑」，「进化」改为「阶段」，统一键帽视觉。
- 首次启动加入新手设置权限向导（输入监控、辅助功能、屏幕录制、通知），也可从设置或右键菜单重开。
- 开始提供 Apple Silicon 与 Intel 分开命名的安装包。

## 十一个页面，五个桌面组件

| 页面 | 能做什么 |
| --- | --- |
| 全景调度台（`⌥Space`） | 全屏浮层：窗口网格 / 列表双视图（按需缩略图、标题、尺寸、应用 CPU / 内存、前台 / 已收起），支持当前桌面 / 所有桌面、当前应用过滤、搜索、数字键 1–9 直达、工作区保存 / 恢复 / 撤销、网格贴靠与单窗关闭；右侧应用与进程排行可点选高亮窗口；顶部六块实时指标与短曲线。无屏幕录制权限时自动降级为图标卡。 |
| 电池 | 电量、健康度、容量、循环、净功率、预计续航 / 充满与适配器协商上限；新增电池养护计划（80–95% 上限、定时应用、温度提醒）与 90 天健康趋势。 |
| 风扇 | 多风扇实时转速、区间、趋势与手动调速；新增四段温控曲线、插电 / 电池预设、安全边界与诊断日志导出；睡眠、退出或过热时恢复系统调速。 |
| 硬件 | 内核（逐核 P/E 负载、内核态 / 用户态、load、Darwin、内存、swap、热状态）、温度、屏幕（亮度、刷新率、实时帧率）、点击（今日 / 会话 / 近 7 天）。 |
| 键盘记录 | 累计阶段、Mac / Windows 热力图、里程碑、可分享周报与节奏画像；新增 WPM、按应用聚合计数、暂停 5 / 15 分钟与周报 JSON；只记次数，不记内容。 |
| 活动 | 今日（活跃、空闲、开屏、切换、CPU / 内存曲线与全景入口）、应用（1 / 7 / 30 天）、网络（曲线、峰值、断连、Wi‑Fi 信号）；新增本周输入回顾与周报导出。 |
| 剪贴板 | 最近 50 条文本历史、搜索高亮、来源应用、置顶、复制 / 删除 / 清空；新增片段、粘贴栈、隐私暂停、按应用排除与可选 AES-GCM 加密落盘。 |
| 组件 | 我的组件 / 探索模板、场景预设条、状态胶囊与全部开关、位置复位；组件默认全关，状态胶囊可显示在桌面顶部。 |
| 窗口 | 打开即自动读取窗口（每 2 秒刷新 CPU / 内存、每 6 秒检查变化），搜索、切换、四档贴靠、双窗并排、收起 / 恢复；支持当前应用 / 当前桌面切换面板与三种切换样式。 |
| 截图 | 区域 / 窗口 / 全屏截图、剪贴板图片显式读取、钉桌面、复制、本机 OCR；新增截后预览条、重复上次区域、自动 OCR 复制、拖拽打码与快捷键录制。 |
| Wi‑Fi | 位置测点、校准、距离粗估；只读当前连接 RSSI / 信道 / 协商速率；新增连接健康评分、中文建议与脱敏诊断报告导出。 |
| 菜单栏 | 12 个子页签：三分区、搜索、拖拽排序、3 个单项热键槽位、预设与电池供电触发、拥挤预警；原生隐藏 / 旧系统回退、箭头状态项与自动收起。 |

桌面组件是应用管理的非 key 浮动小窗，不是系统小组件库里的 WidgetKit 组件；应用退出后不显示。「设置」集中管理外观主题、菜单栏左键行为、全部快捷键、新手权限、活动 / 网络记录、键盘数据、提醒中心、备份 / 诊断 / 更新与分区重置。

| 组件 | 一眼能看到什么 |
| --- | --- |
| 系统资源 | CPU、内存、磁盘占用、负载提示；可选底部网络上下行与电量。 |
| 网络 | 当前路径、实时下载 / 上传速率与近 2 分钟趋势；可只显示下载。 |
| 电池 | 电量、电池净功率、电源适配器；可显示健康度、循环与容量。 |
| 屏幕 | 屏幕亮度、刷新率；可显示今日活跃时长（需开启用机统计）。 |
| 时钟 | 大号时间、日期、可选时段问候与今日进度环，每 30 秒更新。 |

**组件默认与升级规则**：全新安装默认全部关闭，按需在「组件」页开启或一键套用场景。0.5 → 0.6 升级只保留原先选择过的系统资源 / 时钟；0.6 → 0.7 从 `desktopWidgets.v2` 迁移到 `desktopWidgets.v3`，保留已选卡片和选项并过滤下线的鱼缸。拖到屏幕边缘会吸附（22 pt 内），位置自动记住；收起不丢位置；「重置位置」回到右上 / 左上两列默认排列。只开时钟等非监控卡并收起面板时不跑资源采样；系统开启「减少动态效果」时装饰动效停在静帧。

**键盘怎么记？** 一次有效敲击计一次；长按产生的重复键不计，系统安全输入开启时不计。阶段、成就和里程碑按累计记录解锁，休息不掉级。键盘记录和热力图可按今日、近 7 天或累计回看；键位画像只描述按键分布，不推断左右手或输入错误。桌面不提供键盘统计卡。

| 面板内快捷键 / Panel shortcut | 操作 / Action |
| --- | --- |
| `⌘1`–`⌘0` | 电池 · 风扇 · 硬件 · 键盘记录 · 活动 · 剪贴板 · 组件 · 窗口 · 截图 · Wi‑Fi |
| `⌘⇧B` | 菜单栏图标整理 / Menu bar icon organizer |
| `⌘,` · `⌘D` · `⌘Q` | 设置 · 切主题 · 退出 / Settings · Theme · Quit |
| `⌘⇧K` | 键盘记录页开启或暂停统计 / Start or pause keyboard tracking |
| `⌘F` | 组件中心搜索 / Focus Widget Center search |
| `Return` | 剪贴板搜索框复制第一条；窗口 / 组件 / 命令面板打开第一条；权限向导执行主操作 |
| 方向键 / `Tab` | 列表移动选择与聚焦按钮 |
| `⌥Tab` · `⌥⇧Tab`（可改） | 全局呼出快速切换窗口（全部）· 反向选择 |
| `⌥⌘Tab`（可改） | 切换当前应用的窗口 |
| `` ⌥` ``（可改） | 切换当前桌面的窗口 |
| `⌥Space`（可改） | 全局打开全屏全景调度台 |
| `⌥⌘K`（可改） | 全局命令面板：页面、命令、菜单栏图标、剪贴板与片段 |
| `⌥⌘4`（可改） | 全局区域截图（截后显示预览条） |
| `⌥⌘M`（可改） | 全局收起 / 展开菜单栏隐藏区（需先启用整理） |
| `⌘A`（切换面板 / 全景内） | 只看当前前台应用的窗口 |
| `⌘W`（切换面板 / 全景内） | 关闭当前选中的单个窗口 |
| `M` · `⌘R` · `Esc`（全景内） | 最小化 · 刷新窗口与资源 · 关闭全景返回 |
| `F` · `Space` · `C`（全景内） | 全屏 / 切换当前桌面 / 居中（需聚焦搜索留空时）；数字 `1`–`9` 直达前九个窗口 |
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

<img src="screenshots/demo-current.gif" width="400" alt="菜鱼 Mac 小助手 0.11.0 演示：电池、风扇、键盘记录、剪贴板、窗口、组件、菜单栏整理与全景调度台">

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
- **截图、剪贴板与 OCR**：剪贴板文本默认开启，默认最近 50 条、置顶与来源应用名只存内存，退出即清；可在「设置 → 剪贴板隐私与加密」开启 AES-GCM 加密落盘（密钥在钥匙串，失败则拒绝落盘），也可暂停或按应用排除。会跳过密码管理器、敏感 / 临时 / 自动生成类型与疑似密钥文本，**未标记的敏感文本仍可能被记录**；片段与粘贴栈同样仅在本机。截后预览条、拖拽打码与自动 OCR 只处理当前截取的图片，钉图最多 5 张且只在内存。剪贴板图片不会自动捕获，只在点「读取剪贴板图片」时读取并跳过敏感标记，限 30 MB / 12000 px。区域 / 窗口 / 全屏截图由系统截屏工具提供（可能需要屏幕录制权限），只写一个立即删除的临时文件；取消或失败不复制 / 钉上一张。钉图最多 5 张、只在内存；OCR 用本机 Vision（中 / 英），识别文字可显式复制，但不会进入被动剪贴板文本历史。
- **电脑活动 / 默认开启**：首次安装默认开启，可按日统计前台应用名称、标识、活跃秒数与进入前台的次数，可在设置中暂停或清除。连续 5 分钟无输入后计为空闲，息屏和睡眠不计。开屏指屏幕唤醒，不是解锁。活动统计不读窗口标题、网页地址或输入内容，不依赖键盘记录权限。
- **工作标记**：仅将标记的应用标识保存为本机偏好，直至取消或清除数据。工作用时按当前标记计算，浏览器等混用应用无法区分具体工作内容。
- **网络与 Wi‑Fi**：保存网络历史与断网提示默认开启（需允许系统通知），按日累计可用网卡收发字节、采样峰值和 macOS 路径断连（最多 30 天）；流量可能含局域网传输，零流量不等于断网，不检测互联网延迟 / 丢包；断网通知仅在路径从可用变为不可用时触发。Wi‑Fi 实验室只读取当前连接 RSSI / 信道 / 协商速率，不扫描周围网络、不读热点名称 / BSSID；位置标签、最多 200 个测点 / 24 个位置和校准值只存本机；距离是对数模型粗估，单点不能定方向。
- **电池与温度**：电池净功率 = 电池电压 × 电流（保留真实 0 W），健康度优先用满充容量 ÷ 设计容量，预计时间优先采用系统 `TimeRemaining`，否则用容量 ÷ 电流粗估并标注；电源适配器显示充电器标称功率与协商档位上限（电压 × 电流，例如 20 V × 3.35 A ≈ 67 W），它们只是供电上限，不是墙插实时输入功率；macOS 不公开实时输入功率。温度只显示本次实测存在且可读的传感器，Apple Silicon 的 `PMU tdie*`/`PMU2 tdie*` 映射为 CPU/SoC 晶粒测点，不混入板温 / 校准参考；没有独立 GPU 或键盘测温点就隐藏对应卡片。机内温度不代表键盘或皮肤温度。
- **保留与导出**：活动和网络历史独立开关，最多 30 个自然日。可在设置里导出 JSON 或清除，导出不含工作标记、Wi‑Fi 测点、实时曲线和窗口信息。无法识别的活动存档会暂停写入，可先另存原档再决定是否清除。详见[设计取舍与统计口径](docs/caiyu/INSIGHTS.md)与[调研笔记](docs/caiyu/RESEARCH.md)。

- **统一提醒、诊断与自动化（0.11.0）**：提醒规则、最近 80 条记录与安静时段只保存在本机；通知权限关闭时只记录不弹窗。诊断包只含版本、机型、权限状态、功能开关与脱敏摘要，不含用户名、序列号、SSID、窗口标题、剪贴板正文或键位明细；设置导入导出不含历史档与剪贴板。`caiyu://` URL Scheme 与 `--status` / `--json-status` CLI 均为只读或页面跳转，未知链接安全忽略，只在主实例执行。
- **菜单栏整理升级（0.11.0）**：三分区、排序、3 个单项热键槽位、命名预设与电池供电触发只切换菜鱼管理的隐藏分区，不改系统时钟、Wi‑Fi 或控制中心；菜单栏网速状态项使用固定宽度双行布局，读数变化不抖动。拥挤预警只是估算，不保证与系统实际布局逐像素一致。
备份和周报由你主动导出，包含汇总统计，不含输入文本。发布或提交问题时，建议先检查截图、剪贴板内容和统计是否愿意公开。[反馈问题][issues]

## 从源码构建

需要 macOS 13+ 构建机、Swift 5.9 或更新版本（Xcode 16.4 或 Command Line Tools）、Python 3；`rsvg-convert`（Homebrew 的 `librsvg`）可选，没有时会自动回退到 macOS 自带的 QuickLook 渲染图标素材。`build.sh` 默认按当前 Mac 架构编译；可用 `CAIYU_ARCH` 和 `CAIYU_OUT_DIR` 指定目标架构与输出目录，用本地 ad-hoc 签名。运行时不依赖这些构建工具。

```bash
# 当前架构（默认）
bash build.sh

# 分架构构建（0.11.0 发布方式）：Apple Silicon 与 Intel
CAIYU_ARCH=arm64  CAIYU_OUT_DIR="$PWD/build/arm64"  bash build.sh
CAIYU_ARCH=x86_64 CAIYU_OUT_DIR="$PWD/build/x86_64" bash build.sh

open 'build/菜鱼 Mac 小助手.app'
app='build/菜鱼 Mac 小助手.app/Contents/MacOS/Caiyu'
"$app" --version
"$app" --status
"$app" --json-status
"$app" --pages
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

**What's new in 0.11.0.**
- **Menu bar management**: the organizer grows to 12 tabs with visible / expandable-hidden / always-hidden zones, search, drag ordering, three per-item hotkey slots, named presets, battery-power preset switching and a crowding estimate. The status item switches to a fixed-width two-line speed readout (292 pt) so it no longer blocks neighboring icons.
- **Global command palette (`⌥⌘K`)**: search pages, commands, authorized menu bar items, clipboard history and snippets; destructive commands require confirmation and the panel closes on focus loss.
- **Full-screen overview 3.0**: on-demand window thumbnails kept in memory only (icon-card fallback without Screen Recording permission), current-Space filter, number keys 1–9, Space to toggle current desktop, saved window workspaces (positions and sizes only, undoable), list thumbnails and app/CPU/memory sorting. Jumping to a window no longer pulls focus back to the previous app, and typing digits or spaces in the search field no longer triggers shortcuts.
- **Fan curves and battery care**: a four-point CPU temperature curve with AC / battery presets, admin authorization, min/max clamping, thermal fail-safe and diagnostic log export; battery care adds 80–95% daily charge limits, a once-per-day schedule window, temperature alerts and a 90-day health trend (no discharging or calibration).
- **Clipboard and alerts**: history / snippets / paste stack tabs, optional AES-GCM encrypted persistence with a Keychain key, privacy pause and per-app exclusions, plus a unified alert center with thresholds, cooldown, quiet hours and local history.
- **Screenshot, Wi-Fi and reviews**: post-capture preview bar, repeat-last-region, automatic on-device OCR copy, drag-to-redact (flattened before export); Wi-Fi connection health score and redacted report export; weekly input review and JSON export.
- **Settings and automation**: settings quick search, scenario presets, section reset, settings / history / diagnostic export, manual update check, 12 `caiyu://` page links and a read-only CLI (`--version`, `--status`, `--json-status`, `--pages`).
- **Release builds**: separate arm64 and x86_64 DMGs/ZIPs, both requiring macOS 13 Ventura or later. Both architectures pass `--check`, `--check --menu-only` and `--pond-check`, with 90 regenerated isolated snapshots.

**Known boundaries.** Builds are ad-hoc signed and not notarized; there is no Sparkle auto-update (the update check is manual), App Intents / Shortcuts actions and full English UI are future work, and fan / charge-limit writes depend on the specific Mac and macOS version.

**Panels and privacy.** Eleven feature pages plus Settings and five optional desktop cards (System Resources, Network, Battery, Screen, Clock; app-managed floating panels, not WidgetKit widgets). Keyboard logging uses Input Monitoring only and stores aggregates (seven days of daily detail plus lifetime locally), never typed text, input order, per-event timestamps or app names; Secure Input and key repeats are skipped. Window titles exist only in memory while the page/switcher/overview is open and are cleared on close; restore data stays in process memory. The menu bar organizer reads which apps have menu bar icons; the hidden app list and seen names stay local, and system items remain visible. Clipboard text history (50 items plus pins and source app names) stays in memory by default; optional AES-GCM persistence keeps its key in the Keychain, and unmarked sensitive text may still be captured. Snippets and the paste stack stay local. Alert rules, diagnostic bundles and settings exports contain no clipboard text, window titles, SSID, key-level input or usernames. Clipboard images and OCR run only on explicit button presses and stay in memory; OCR text does not enter the text history. Activity and network history are on by default, kept locally for up to 30 days, and can be paused/exported/cleared in Settings. Live FPS is display-link cadence, not per-app rendering FPS; adapter values are rated/negotiated ceilings, not live wall-side input power. Fan control depends on hardware and appears only on Macs with fans.

**Build or get help.** Install Xcode Command Line Tools (Swift 5.9+), Python 3 and optionally `rsvg-convert` (`librsvg`), then run the [build and self-check commands](#从源码构建). The 90 isolated screenshots and current-source demo GIF are in the gallery above. Back up keyboard records from Settings before moving to another Mac; restore merges statistics. Before removing the app, turn off launch at login, quit it and revoke any permissions you no longer need. Read the [release notes][release], [product research](docs/caiyu/RESEARCH.md), the [illustrated project story][blog] (Chinese), or [file an issue][issues].

## License

[MIT](LICENSE) © 2026 cykx-ok

[dmg-arm64]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.11.0/CaiyuAssistant-0.11.0-arm64.dmg
[zip-arm64]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.11.0/CaiyuAssistant-0.11.0-arm64.zip
[dmg-intel]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.11.0/CaiyuAssistant-0.11.0-intel.dmg
[zip-intel]: https://github.com/cykx-ok/caiyu-mac/releases/download/v0.11.0/CaiyuAssistant-0.11.0-intel.zip
[release]: https://github.com/cykx-ok/caiyu-mac/releases/tag/v0.11.0
[releases]: https://github.com/cykx-ok/caiyu-mac/releases
[blog]: https://cykx-ok.github.io/posts/10/
[issues]: https://github.com/cykx-ok/caiyu-mac/issues