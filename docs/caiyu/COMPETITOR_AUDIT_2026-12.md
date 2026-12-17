# 菜鱼 Mac 小助手 · 全面竞品调研与 0.11+ 优化路线

日期：2026-12-17  
基线：菜鱼 Mac 小助手 0.10.0（11 个一级页 + 设置、5 张桌面卡片、全景调度台 2.0、窗口自动读取与 CPU/内存徽标、菜单栏图标整理、独立风扇页与手动调速、90 张隔离快照）  
范围：2026-12-14 至 2026-12-17 阅读的 20 余款产品公开更新日志、官网与文档。版本和功能以页面所见为准，不冒充长期市场报告。

## 一句话结论

**0.10.0 已经把“功能宽度”补齐了；下一步的差距不在再加页面，而在“入口效率、模块纵深、隐私与数据生命周期、可信分发”四件事。**

竞品里最值得抄的不是功能数量，而是四种产品能力：

1. **菜单栏管理从“隐藏名单”走向“三分区 + 布局预设 + 搜索 + 单项热键 + 触发条件”**（Ice、Ice 2、Bartender 6）。
2. **窗口切换从“列出窗口”走向“可操作预览 + 多套快捷键/过滤 + 键盘流 + 按桌面过滤”**（AltTab、DockDoor）。
3. **监控工具从“实时读数”走向“告警规则 + 历史导出 + 合并状态项 + 低开销”**（Stats、iStat Menus、TG Pro、iStatistica）。
4. **专精工具都把“暂停采集、排除敏感、自动过期、导出/备份、无障碍、签名更新”做成主路径**，而不是藏在角落（Maclip、WhatPulse、AlDente、Wi-Fi Explorer、Sparkle 文档）。

同时保持既有边界：不做账号/云同步/遥测/内嵌 AI，不装内核扩展或常驻特权守护进程，不自动关窗，不伪造 FPS 或墙插实时功耗，不把桌面卡片改成 WidgetKit 小组件。

---

## 一、竞品观察：按能力域整理

### 1. 菜单栏管理

- **Ice**（GPL-3.0，macOS 14+）：把菜单栏分成 Visible / Hidden / Always-hidden；支持悬停、点击空白、滚动/轻扫、快捷键呼出；自动收起；独立 Ice Bar；菜单栏项搜索；拖拽排序；间距；菜单栏外观；单项热键（reveal-only / reveal-and-click / 左键 / 右键 / toggle-pin）；命名布局快照；按显示器布局；profiles + triggers；JSON 设置导入导出。0.11.12 新增“不授予屏幕录制权限时的 limited mode”；0.11.11 加入菜单栏搜索与明暗菜单栏外观。来源：<https://jordanbaird.github.io/ice-releases/ReleaseNotes.html>、<https://platform.beeknoee.com/github/jordanbaird/Ice>、<https://project-awesome.org/r/jordanbaird-Ice-1>
- **Ice 2**（dragonapp 维护分支）：2026-12-13 的 3.2.0 修复隐藏列表与登录启动；3.1.3 在“系统移除未验证/未公证应用图标”时暂停隐藏、无法读取整个菜单栏时显示全部项、睡眠/退出后不再重新隐藏；支持 8 种语言与 3 条更新通道；2.8.6 空闲 CPU 0.81%。来源：<https://www.dragonapp.com/ice-2/>
- **Bartender 6**：6.0 重写适配 Tahoe，加入 Widgets、Styles、Presets & Triggers（Battery / App / Wi-Fi / Location / Time / Script）、Groups、菜单栏搜索、Quick Search；6.3.0 的 On-Demand 模式不接管鼠标直到用户要求排列，Automatic 等鼠标停下后再移动，减少移动与紫点。来源：<https://macbartender.com/Bartender6/release_notes/>、<https://sixcolors.com/post/2026/05/bartender-6s-new-pro-feature-turns-the-macbook-notch-into-a-dynamic-peninsula/>

对菜鱼的启发：0.10.0 已经有按应用勾选隐藏、箭头状态项、自动收起和 `⌥⌘M`，但“可见/隐藏/永久隐藏”三段、拖拽排序、搜索、单项热键、布局预设/触发器还没有。菜单栏拥挤时的“溢出/被刘海或应用菜单挡住”也是用户真实痛点（用户反馈过“菜单栏东西多了就会遮住”）。

### 2. 窗口切换与全景

- **AltTab 11.12.0**（2026-12-15）：3 种样式（缩略图 / 应用图标 / 纯文字列表）、输入即搜索、自动缩略图尺寸、最多 9 套独立快捷键 + 过滤；11.x 用 WindowServer 事件替代 Accessibility 来提升呼出速度、降低 CPU；11.12 适配 macOS 27.3+ 权限引导。来源：<https://alt-tab.app/changelog-bare>
- **DockDoor 1.42.5**（2026-11-18）：1.41.0 加入触控板窗口手势、手势灵敏度、吸附区域预览、触觉反馈、设置搜索、设置 JSON 导入导出；1.39 支持 Dock 文件夹预览/排序；Pro 支持 20fps 实时预览、每显示器/每桌面 Dock profile、Space 过滤、实时应用图标。来源：<https://dockdoor.net/CHANGELOG.html>

对菜鱼的启发：全景调度台 2.0 已有网格/列表、分组、资源排行、贴靠、单窗关闭、键盘导航。下一步应补“可操作缩略预览 + 当前桌面/多屏过滤 + 多套呼出预设 + 窗口布局工作区”，并在无屏幕录制权限时优雅降级。

### 3. 系统监控与资源读数

- **Stats 3.1.4**（2026-12-13，MIT）：模块化菜单栏监控；3.1.0 支持合并模块的完整 popup、单菜单栏项选项、关闭折线渐变；3.1.1 加入 Clock 模块与 Disk USB 速率，首次启动加 Preset selector 让用户选择模块组合；3.1.4 隐藏不可用的温度/频率读数、修菜单栏多余空白与合并模块重叠、减少启动内存（设置/更新/支持窗口懒加载）与格式器缓存。来源：<https://www.mac-stats.com/releases>、<https://opendmg.app/apps/stats/>
- **iStat Menus 7.5**（2026-09-14）：逐核 P/E 核与 super core 支持、组合模式、通知规则、网络接口图标模式、M3/M4 风扇控制改进、Liquid Glass 菜单；付费一次买断。来源：<https://bundl.run/apps/istat-menus>、<https://cindori.com/reviews/best-mac-performance-monitor-apps>
- **iStatistica**：系统监控之外提供通知与动作、CSV 导出、Web/REST API 与 Sensors 插件。来源：<https://apps.apple.com/cn/app/istatistica/id1025822138?l=en-GB&mt=12>

对菜鱼的启发：0.10.0 的实时曲线和六块指标已经够用；缺的是“告警规则中心、历史保留与导出、菜单栏合并/阈值变色、可验证的能效预算”。另外，读不到的传感器隐藏、折线遇到缺数据要断开而不是连成假线，都是值得对齐的诚实细节。

### 4. 风扇与热管理

- **Macs Fan Control 1.5.23**（2026-10-28）：自定义 RPM、任意传感器联动 fan curve、S.M.A.R.T. 温度、菜单栏温度/风扇显示、命名预设（免费 3 个，Pro 无限）、预设快捷键（Cmd+S）、退出自动恢复系统控制。来源：<https://macsfancontrol.net/>、<https://macs-fan-control.com/buy.html>
- **TG Pro 2.105**（2026-11-08）：Auto Boost 按 CPU/GPU/Drive 等传感器设阈值，并按电源适配器/电池分别配置；渐变时间 1–120 秒；温度告警（本机通知、邮件、CSV 日志）；诊断与 support package 保存；Siri 后自动恢复风扇；Apple 公证 + Hardened Runtime + 独立安全服务；不做 tracking。来源：<https://www.tunabellysoftware.com/tgpro/releasenotes/>、<https://www.tunabellysoftware.com/tgpro/>、<https://www.tunabellysoftware.com/support/tgpro_tutorial/>

对菜鱼的启发：菜鱼已有管理员授权后手动调速、安静/均衡/强劲/最高预设、睡眠/退出/过热自动恢复。下一层是“多段曲线 + 交直流两套规则 + 回差/渐变时间 + 预设导入导出 + 热诊断包 + 告警日志”。

### 5. 电池养护

- **AlDente**（v1.40 线）：充电上限、Sailing Mode、Heat Protection、Calibration、Top Up、按时间计划、Shortcuts、MagSafe LED 控制、手动睡眠控制；自动放电/校准/热保护依赖特权 helper。来源：<https://apphousekitchen.com/>、<https://aldente.cn/blog/>、<https://www.turtlebar.app/guides/best-mac-battery-apps>
- **BatFi / Tend**：BatFi 支持按时间/地点切上限与低电量模式触发；Tend 提供充电高温提醒、健康记录、7/30 天应用能耗汇总。来源：<https://www.turtlebar.app/guides/best-mac-battery-apps>、<https://tendmac.app/vs/aldente>
- 评测汇总指出 macOS 26.4 起 Apple Silicon 系统已内置 80–100% 手动 Charge Limit；AlDente 等仍以更低上限、热保护、放电/校准、计划等能力区分。来源：<https://www.turtlebar.app/guides/best-mac-battery-apps>

对菜鱼的启发：菜鱼坚持只调用系统自带充电上限、不装特权 helper 是对的。可在不越界的前提下做“养护计划 + 温度提醒 + 健康趋势 + 临时充满/明天恢复”的轻量体验；没有系统 API 的动作要明确引导到系统设置，不能假装已暂停充电。

### 6. 剪贴板

- **Maclip 1.2 / 1.1**：Paste Stack 顺序粘贴、合并多条、按应用粘贴规则（保留格式/纯文本/Markdown）、Snippets 占位符（`{date}`、`{time}`、`{clipboard}`、`{cursor}`）、智能筛选（应用/类型/时间）、TOTP/2FA 验证码 5 分钟后自动从历史和剪贴板删除、模糊搜索、保留期 1 天–1 年/不限、Go to Source。来源：<https://www.maclip.cc/changelog>
- **Maccy / Paste / Raycast Clipboard / Clip 4 Breakfast**：键盘优先、打开即搜、置顶/集合、纯文本粘贴、粘贴栈、片段；Maccy 本地免费开源、不记录密码管理器、不走云同步；Paste 以 iCloud 同步与 pinboards 为卖点；Clip 4 Breakfast 有粘贴前脱敏审阅（Safe Paste）与内存占用显示；Raycast 免费版 3 个月历史、Pro 更长保留。来源：<https://pasteapp.io/blog/best-clipboard-manager-for-mac>、<https://clip4breakfast.app/compare>、<https://favtray.com/blog/best-clipboard-managers-mac>、<https://www.raycast.com/changelog>

对菜鱼的启发：菜鱼剪贴板目前是“50 条内存文本历史 + 搜索 + 来源 + 置顶”，隐私默认好，但缺“可配置保留/加密落盘、敏感条目排除与自动过期、全局搜索面板、粘贴栈、Snippets、按应用纯文本粘贴”。

### 7. 键盘记录与用机记录

- **WhatPulse 7.0 / 6.3**：键盘热力图自动适配键盘布局、鼠标热力图、按应用与窗口标题统计（可按应用排除标题）、由按键模式推断字数但不存文本、运行中一键暂停采集（暂停期间不补记）、输入历史重做（小时/天/周/月/年分组）、导出、紧凑托盘概览。来源：<https://whatpulse.org/?default=true>、<https://whatpulse.org/blog/2026-07-14-whatpulse-6-3>、<https://whatpulse.org/releasenotes?beta=true&page=3>
- **Pulse**：自动测 WPM/准确率、识别并排除自动补全/AI 产生的合成按键、纯本地数据库、无账号/云/遥测。来源：<https://pulsetyping.com/ja>
- **Timing 2026.8**（2026-12-15）：自动追踪应用/文档/网页时间线、规则与排除、项目归类、日历集成、空闲检测；导出 PDF/XLSX/CSV/HTML；可选本地 MCP 供外部代理查询。来源：<https://timingapp.com/changes>、<https://timingapp.com/features?lang=zh>
- **Raycast Wrapped**（v2.17，2026-12-15）：年度回顾与可复制为图片的统计卡片；v2.16 在 Root Search 上方放最多 4 个 Widgets。来源：<https://www.raycast.com/changelog>

对菜鱼的启发：菜鱼键盘记录已有布局热力图、阶段、里程碑与周报，应补“速度/节奏、按应用分布（不读标题/文本）、暂停采集与排除应用、导出”；用机记录应把周报升级为日/周/月/年度回顾，并支持图片/PDF/Markdown/CSV。不碰“每日目标/打卡/连击”（0.6 已明确不做）。

### 8. 截图工作台

- **CleanShot X 5.0.5 / 5.0**：5.0 的 Studio Mode 与视频编辑器（智能跟随缩放、裁剪、光标平滑、运动模糊、背景、硬件编码渲染）；5.0.3 调整区域/自拍/放大镜 UI、新增 JPEG 质量、方向键移动光标、扩充 URL Scheme 参数；4.8 加入滚动截图（含横向）、OCR 自动语言识别、颜色选择器、WebP/HEIC、预设批量应用。来源：<https://cleanshot.com/changelog>
- **Shottr 1.10**（2026-11-09）：轻量（约 2.5 MB）、区域/滚动截图、钉图、OCR/QR、图片叠加、屏幕标尺；1.10 新增可恢复上一张并保留可编辑标注、文件名模板、旋转、从剪贴板载入图片全局热键。来源：<https://www.shottr.cc/>
- **Optic**：只用本机 Vision 做 OCR，支持 21 种语言、最多 20 条历史、无网络访问、无账号/分析。来源：<https://opticocr.eu/blog/cleanshot-x-alternative-ocr>

对菜鱼的启发：菜鱼的截图工作台已经有区域/窗口/全屏/剪贴板图、钉图、复制、本机 OCR、全局 `⌥⌘4`。最该补的是“截后即时浮层、打码/标注、重复上次区域、OCR 结果直接复制、文件名模板、可恢复上一张”；不上云、不做录屏编辑。

### 9. Wi-Fi 分析

- **WiFi Explorer 3.8**（2026-12-03）：支持 Wi-Fi 8（P802.11bn Draft 2.0）解码、更清晰的连接状态与扫描按钮、侧栏可读性/加粗标题/Increase Contrast；3.7 用 Network Insights 替代 Issues inspector，给出安全、弱信号、信道重叠的明确建议，并改进 CSV 导出（含 Beacon Mode/Count）。来源：<https://www.intuitibits.com/release-notes/wifiexplorer/>
- **NetSpot 6.1.6456**（2026-11-16）：Wi-Fi 现场勘测、多楼层规划、实时热图预览、扫描/测速/报告导出。来源：<https://opennavo.com/apps/netspot/versions>

对菜鱼的启发：菜鱼 Wi-Fi 页是“位置测点 + 距离粗估”，聚焦当前连接，不读热点名。下一版可做“当前连接健康（RSSI/噪声/SNR/信道/频宽/协商速率/安全类型）+ 30 分钟曲线 + 中文建议 + 诊断报告导出”；周边扫描仅作为显式授权的可选实验，不持久化周边网络，不做重型楼层热图。

### 10. 桌面卡片与组件

- **Widgetter / WidgetWall**：自由摆放、缩放、配色、置顶于窗口之上；WidgetWall 提供时间/日历/番茄钟/系统统计等并支持自由调整。来源：<https://favtray.com/blog/best-mac-widgets-glanceable-apps>、<https://setapp.com/how-to/widgets-on-mac>
- **Notch Space**：悬浮卡片可只在桌面或每个 Space 显示；音乐/待办/日历/启动器/护眼提醒；可一键关闭全部组件；1.1.8 的 Dot glances 与 Pinned Notch HUD 提供折叠态 glance。来源：<https://www.notchspace.com/blog/mac-desktop-widgets-notch-space>
- **Raycast Widgets**（v2.16）：Root Search 上方最多 4 个可缩放、重排、配置的 glance widget。来源：<https://www.raycast.com/changelog>
- Apple 自带桌面小组件会随壁纸着色/通透，但会被窗口盖住，不是常驻悬浮层。来源：<https://macplus.pro/aesthetic-widgets-mac.html>

对菜鱼的启发：菜鱼桌面卡片是 AppKit 管理的非 key 浮动窗，默认全关，这个方向应保留。下一版补“自由缩放、网格吸附、透明度、置顶/沉底、仅当前桌面、场景预设、一键隐藏全部”，以及一张可选的“状态胶囊”卡。

### 11. 分发、更新与质量基线

- **Sparkle 2**：更新必须经 HTTPS 分发、Developer ID 签名并公证、EdDSA 签名更新包与 appcast（含 delta）；建议签名 feed；每次发布递增 build number；支持分架构 appcast 与带语言属性的发布说明。来源：<https://sparkle-project.org/documentation/>、<https://sparkle-project.org/documentation/publishing/>
- **Apple 公证**：2019-06-01 之后通过 Developer ID 分发的软件需公证；要求 Developer ID 证书、Hardened Runtime、安全时间戳、不含 `get-task-allow`，使用 `notarytool`。来源：<https://developer.apple.com/cn/documentation/security/notarizing-macos-software-before-distribution>
- 竞品分发观察：Stats、Ice、AlDente、NetSpot 都提供 Homebrew cask；Ice 2 提供 3 条更新通道；TG Pro 明确标注 notarized + Hardened Runtime + 无 tracking；Wi-Fi Explorer 提供 Increase Contrast 与更可读的侧栏；Marla 提到 VoiceOver 标签与全键盘导航（App Store 文案）。

对菜鱼的启发：当前 Release 是 ad-hoc 签名、README 明确说明未公证；这是 GitHub 分发最大的信任摩擦。应把“手动检查更新 + SHA-256 + 可选登录时联网开关”先做起来；具备开发者账号后补 Developer ID 公证、staple、Sparkle EdDSA 更新通道与 Homebrew cask。

---

## 二、0.11+ 优化清单（33 项，按优先级）

优先级说明：**P0** 直接解决高频痛点、投入可控，建议进入 0.11.0；**P1** 增强纵深与留存，拆到 0.11–0.12；**P2** 需要更多验证或权限边界，作为实验/后续。

### A. 菜单栏与快捷入口

#### 1. [P0] 菜单栏整理升级为“可见 / 隐藏 / 永久隐藏”三分区
- 竞品依据：Ice 的三段式与拖拽排序、单项热键；Bartender Groups 与 Quick Search。
- 0.10.0 现状：按应用勾选隐藏名单；macOS 27 走系统原生可见性，macOS 26 及更早用箭头 + 分隔线回退；5/15/30 秒自动收起与 `⌥⌘M`。
- 迭代方案：列表改为三分区（始终显示 / 可展开隐藏 / 永久隐藏）；支持拖拽排序并实时预览；每个条目可设单项热键（展开并点击 / 仅展开 / 右键）；搜索过滤条目；退出或关闭整理恢复全部图标。
- 验收：三区状态与顺序跨重启保留；单项热键冲突检测；不改变系统时钟、Wi-Fi、控制中心；无辅助功能权限时保留只读列表与权限说明。

#### 2. [P0] 菜单栏拥挤预警 + 刘海/外接屏安全布局 + 紧凑状态项
- 竞品依据：Ice 的独立 Bar、间距与“无法读取菜单栏时显示全部项”；Ice 2 对图标被系统移除的暂停保护；Bartender 的 On-Demand 模式。
- 0.10.0 现状：图标模式固定 30 pt，网速模式固定 118 pt；用户已反馈“东西多了会遮住/太长”。
- 迭代方案：估算状态项总宽与屏幕可用宽度（含刘海安全区），接近溢出时在整理页给出提醒；提供“紧凑状态项”预设：仅图标 / 两行叠放 上↑下↓ / 合并为一个状态项（CPU+网速+电池）；按显示器 UUID 记住隐藏区和展开行为。
- 验收：30 个以上状态项压力样例不抖动；图标/网速/合并项宽度恒定；外接屏与刘海屏分别保存；溢出时优先保留用户标记为“始终显示”的项。

#### 3. [P1] 菜单栏搜索浮层
- 竞品依据：Ice 0.11.11 菜单栏搜索；Bartender Quick Search；Raycast Widgets 式 glance。
- 0.10.0 现状：只能通过图标或整理页逐个找，没有全局搜索。
- 迭代方案：热键呼出搜索框，模糊搜索菜单栏项、菜鱼 11 个页面与常用命令；Enter 打开菜单项或执行命令，Esc 关闭；结果列表不落盘；读取菜单栏项标题/图标只在面板可见时缓存内存。
- 验收：50 项内输入过滤 < 50 ms；无屏幕录制权限时仍能搜菜鱼命令与已授权菜单项标题；不记录搜索历史。

#### 4. [P1] 菜单栏布局预设与触发条件
- 竞品依据：Bartender Presets & Triggers（电池/App/Wi-Fi/位置/时间/脚本）；Ice profiles 与 triggers；Glacier 触发器。
- 0.10.0 现状：只有一套全局隐藏名单。
- 迭代方案：保存命名布局快照（如“工作”“会议”“续航”“外接屏”）；手动热键或条件触发（电池供电、全屏应用、指定前台 App、时间段、外接显示器）；触发只切“菜鱼管理的隐藏分区”，不动系统项；提供一键回到默认。
- 验收：预设 JSON 可导出导入；触发条件含优先级与回退；切换失败恢复上一布局；不申请定位权限。

#### 5. [P0] 全局命令面板（键盘直达所有能力）
- 竞品依据：Raycast Root Search + Widgets、Maccy 键盘优先搜索、Ice 搜索面板。
- 0.10.0 现状：已有 4 个全局热键与面板内 `⌘1`–`⌘0`、`⌘⇧B`，但切换页面/暂停采集/导出/切主题仍需多次点击。
- 迭代方案：新增可改热键（默认建议 `⌥⌘Space`）打开紧凑命令面板：fuzzy 搜索页面与 20+ 命令（打开全景、暂停键盘记录、开关菜单栏整理、区域截图、清空剪贴板需二次确认、导出今日报告等）、最近 5 条剪贴板（敏感条目跳过）、当前窗口切换；支持首字母/拼音缩写。纯导航命令不需要新权限；需要辅助功能的命令在结果里标注并给授权入口。
- 验收：全键盘操作；危险命令二次确认；热键冲突提示；面板失焦即关；不新增后台轮询。

### B. 全景调度台与窗口

#### 6. [P0] 全景调度台 3.0：可操作缩略预览
- 竞品依据：DockDoor 实时窗口预览与预览上的关闭/最小化/全屏/退出；AltTab 三种样式与自动缩略图尺寸。
- 0.10.0 现状：全景 2.0 是网格/列表卡片（应用图标、标题、大小、CPU/内存、前台/已收起徽标），无真实窗口缩略图。
- 迭代方案：进入全景且已授屏幕录制时，按需为可见窗口生成一次性缩略图（仅内存、不落盘、关闭即清）；无权限时降级为现有图标卡；卡片悬停/选中显示动作条：聚焦、最小化、最大化/全屏、左/右半屏、居中、关闭单窗；透明度和圆角与现有主题一致。
- 验收：打开全景才刷新，关闭后不继续截屏；≥20 个窗口缩略图分批加载、可交互 < 300 ms；失败窗口保持图标卡；不保存标题/图像。

#### 7. [P0] 全景键盘流：当前桌面过滤、多屏定位、快捷动作
- 竞品依据：AltTab 9 套过滤/快捷键；DockDoor 按 Space 过滤与每显示器 profile；Tab Manager Plus 的键盘优先选择。
- 0.10.0 现状：支持搜索、按应用分组、当前应用过滤、方向键/回车、`⌘W` 关闭、`M` 最小化、贴靠快捷键；尚无“仅当前桌面”与数字直选。
- 迭代方案：顶部加“当前桌面 / 所有桌面”切换（读取窗口所在 Space 需辅助功能或私有 API 时，明确能力边界并做降级）；`1`–`9` 直跳前九个窗口；`/` 聚焦搜索；`F` 全屏、`⌥←/→` 半屏、`C` 居中；多显示器时在主屏打开全景并可选择在鼠标所在屏打开；右侧排行点击后高亮该应用的窗口。
- 验收：全部动作键盘可达；单窗关闭始终是唯一批量边界（不做批量关闭）；跨屏贴靠失败回滚；无权限时只显示当前可见窗口。

#### 8. [P1] 多套呼出快捷键与切换器样式
- 竞品依据：AltTab 最多 9 套独立快捷键与过滤、缩略图/图标/文字三样式、自动缩略图尺寸。
- 0.10.0 现状：一套 `⌥Tab`（支持反向 `⌥⇧Tab`），快速切换面板为紧凑列表。
- 迭代方案：设置里提供 3 个预设槽位：最近窗口 / 仅当前应用 / 当前桌面；每套可设快捷键、过滤、排序（最近使用 / 按应用 / 占用高）；样式可切换“缩略图 / 应用图标 / 文字列表”，缩略图尺寸自动适配屏宽。
- 验收：快捷键冲突统一检测；每套配置独立持久化；呼出到首帧在 M 系列 < 120 ms（冷启动首次除外）；减少动态效果下不做缩放动画。

#### 9. [P1] 窗口布局工作区（只保存位置与尺寸）
- 竞品依据：Rectangle 的尺寸循环/边缘吸附；DockDoor 的屏幕边缘预留与 AppleScript；AltTab 的窗口管理思路。
- 0.10.0 现状：已有单窗四档贴靠、双窗并排、跨屏恢复；没有“整套窗口布局”记忆。
- 迭代方案：把当前打开的窗口位置/尺寸保存为命名工作区（如“开发”“会议”“写作”），恢复时逐窗移动，窗口已关闭或拒绝改动则跳过并列出结果；支持多显示器坐标校验与撤销本次恢复；绝不自动关闭或新建内容。
- 验收：窗口标识失效时安全跳过；不同分辨率/缩放不越界；恢复操作可一键撤销；不读取窗口内容。

#### 10. [P1] 进程—窗口联动与异常资源高亮
- 竞品依据：活动监视器的进程排序与退出；iStat Menus 按应用排序；Stats 与 MiniStats 的 Top 进程展示与快速退出。
- 0.10.0 现状：全景右侧已有应用/进程 CPU、内存排行和活动监视器入口；每窗口显示所属应用 CPU/内存。
- 迭代方案：点击进程行高亮其所有窗口；按应用汇总“窗口数 / CPU 合计 / 内存合计”；支持按 CPU、内存、窗口数、最近使用排序；非前台应用持续占用 > 阈值时仅在卡片上变色提示（不自动结束进程，退出需二次确认）；CPU 显示改为采样区间增量而不是累计值。
- 验收：进程与窗口归属正确（同一 bundle 多进程取合计/最大策略写清）；仅全景打开时每 2 秒刷新；退出确认框默认取消。

### C. 监控、告警、历史与性能

#### 11. [P0] 统一提醒中心（阈值 + 持续时间 + 冷却 + 安静时段）
- 竞品依据：TG Pro 温度通知/CSV；Stats 通知规则；AlDente Heat Protection 提醒；Wi-Fi 断连提醒；MiniStats 负载告警。
- 0.10.0 现状：已有断网提示、过热自动恢复系统风扇；其他指标没有统一规则与历史。
- 迭代方案：规则列表覆盖 CPU 持续高占用、内存压力高、温度过高、风扇手动模式异常回退、电池温度偏高、Wi-Fi 断连/恢复、磁盘剩余空间低；每条规则可启用、阈值、持续时长、冷却时间、安静时段；通知按钮直达对应页面；保留最近 20 条本地告警历史；提供“测试通知”。
- 验收：滞后阈值避免抖动（如高 90%/恢复 80%）；勿扰/安静时段不弹横幅但记历史；默认只开断网与过热，其他保守默认关闭；不发送邮件、不联网。

#### 12. [P1] 统一“本机历史与导出”中心
- 竞品依据：Stats 历史与预设；Timing 导出 PDF/XLSX/CSV/HTML；WhatPulse 导出；iStatistica CSV；TG Pro CSV；Maclip 保留期设置。
- 0.10.0 现状：活动/网络可导出汇总 JSON、键盘记录可导出备份 JSON；其他曲线与告警只在内存；没有统一占用与按类清除页面。
- 迭代方案：统一存储面板：按类别显示条数、占用、保留期（7/30/90 天/不限，网络/活动最多 90 天）；每类单独导出 CSV/JSON 与清除；设置导出与历史数据分离；显示写入失败与只读状态，损坏档回退而不覆盖。
- 验收：导出带 schema 版本与字段说明；清空二次确认；占用量与实际文件一致；剪贴板文本历史不进入持久化导出（除非用户显式导出）。

#### 13. [P1] 监控能效预算与自适应采样
- 竞品依据：Stats 懒加载设置/更新窗口与格式器缓存；AltTab 用 WindowServer 事件降低开销；Ice 2 2.8.6 空闲 CPU 0.81%；Stats 3.1.4 减少登录后重复实例与冗余空间。
- 0.10.0 现状：已有“只开非监控卡片不跑采样”等节流；仍有多页面独立计时器。
- 迭代方案：合并为一个中央采样调度器；面板隐藏、锁屏、全屏演示、低电量模式自动降到 0.2–0.5 Hz 或暂停；设置/截图/Wi-Fi 等页懒加载；字节/数字格式器与进程图标缓存；增加 `--perf-check` 输出空闲 CPU、wakeups/s、RSS 与 2 小时稳定性。
- 验收：M 系列空闲 60 秒均值 CPU < 0.5%、wakeups ≤ 15/s、RSS < 120 MB、2 小时无持续增长；插上外接屏/切换深浅色不重复注册定时器；唤醒后 1 秒内恢复。

#### 14. [P1] 菜单栏状态项多槽位合并与阈值变色
- 竞品依据：Stats 3.1.0 合并模块 popup 与单菜单栏项选项；iStat Menus 组合模式与网络接口图标模式。
- 0.10.0 现状：图标/网速固定宽度，但资源项之间还不能合并成多槽位，也没有阈值变色。
- 迭代方案：允许在菜单栏一个状态项内并排/上下排列 2–3 个槽位（CPU、内存、网速、温度、风扇、电池）；每个槽位可选固定数值/迷你 sparkline/图标；超阈值变琥珀/红；悬停 tooltip 给出完整读数与“打开菜鱼”提示；宽度按最大样例固定，禁止因读数位数变化而抖动。
- 验收：每套槽位组合在 30/40 pt 高度下不裁切；不可读传感器自动隐藏槽位且不占位；VoiceOver 读完整数值；不改变系统时钟与输入法位置。

#### 15. [P1] 系统诊断包导出
- 竞品依据：TG Pro support package（上传失败可保存文件）；WiFi Explorer 的网络建议与 CSV；Stats 对不可用数据的隐藏。
- 0.10.0 现状：无集中诊断导出；排查权限/传感器/风扇问题靠截图与口述。
- 迭代方案：设置 → 诊断导出：OS 版本、机型标识符、架构、菜鱼版本、各权限 preflight 状态、已启用功能、传感器/风扇能力探测结果、最近 50 条脱敏应用日志（不含键盘内容、剪贴板文本、窗口标题、SSID）；导出前预览并允许取消。
- 验收：导出文件不含用户名/序列号/SSID/窗口标题；离线可用；连续导出两次内容可复现；体积 < 2 MB。

### D. 风扇与电池

#### 16. [P0] 风扇多段温控曲线与场景预设
- 竞品依据：Macs Fan Control 的传感器联动 fan curve、命名预设与快捷键、退出自动恢复；TG Pro 的 Auto Boost 传感器阈值、电源适配器/电池分栏、1–120 秒渐入。
- 0.10.0 现状：已有系统/手动模式、安静/均衡/强劲/最高预设、滑块、睡眠/退出/过热自动恢复系统调速。
- 迭代方案：在手动 RPM 之上加“自动曲线”模式：选择温度源（CPU/GPU/电池，读不到就不出现），配置 3–6 个温度点对应目标 RPM/百分比，设置回差 2–5°C 与渐变时间 1–120 秒；交流电与电池各存一套；命名预设支持导出/导入与可选全局热键；任何传感器失效、睡眠、退出、过热都立即恢复系统控制并记录事件。
- 验收：阶跃响应无振荡（模拟温升调速序列测试）；曲线目标被风扇 min/max 夹紧并在界面显示；未授权/管理员失败时只能看曲线不能生效；Intel/Apple Silicon 按实际 SMC 能力降级；不承诺所有机型可写风扇。

#### 17. [P1] 风扇热诊断与趋势日志
- 竞品依据：TG Pro CSV 日志与支持包；Macs Fan Control 菜单栏温度图表；Stats 的历史折线遇到缺失断开。
- 0.10.0 现状：风扇页有实时转速、区间、模式与趋势，但没有 CSV/诊断事件日志。
- 迭代方案：记录最近 30 分钟（可选 24 小时）RPM/目标/温度/模式，导出 CSV；记录“手动调速开始/结束、过热回退、睡眠恢复、写入失败”事件；折线缺测点断开而非连成直线；导出按钮在风扇页与诊断包都可到达。
- 验收：CSV 列名稳定（timestamp, fan, current_rpm, target_rpm, min_rpm, max_rpm, temp_c, mode）；事件不含用户数据；时间戳用本地时区带偏移。

#### 18. [P0] 电池养护计划与温度提醒（不越权限边界）
- 竞品依据：AlDente 的 Top Up、Sailing、按时间计划与 Heat Protection；BatFi 的时间/地点规则；Tend 的高温提醒；系统 macOS 26.4+ 自带 80–100% 上限。
- 0.10.0 现状：显示健康度、容量、循环、净功率、续航/充满、适配器上限；系统支持时可设 80–100% 五档上限。
- 迭代方案：在系统充电上限可用的机型上增加轻量计划：“临时充满到明早 8 点 / 今晚保持 80% / 周末 80%”，到点恢复原上限并通知；计划生效前明确展示将调用系统设置或需要用户确认的步骤；若系统未提供可写 API，则按钮直接打开系统电池设置并说明“请在系统里确认”，不假装已设置。电池温度超过可配置阈值且正在充电时，提醒“温度偏高，建议暂停充电或移到阴凉处”，提供打开系统电池设置按钮。不自动放电、不校准、不装 helper。
- 验收：所有“暂停充电”表述只出现在系统真的支持时；计划错过（睡眠/关机）后不补执行，而是提示；温度阈值默认 40°C 且可关。

#### 19. [P1] 电池健康趋势与充电行为回看
- 竞品依据：coconutBattery 容量/循环历史；Tend 健康记录与 7/30 天能耗；AlDente 充电状态记录；Maclip 可配置保留期。
- 0.10.0 现状：只显示当前健康度、容量、循环与功率，没有趋势图。
- 迭代方案：每日最多记录一次健康度/最大容量/循环/电池温度；画出 7/30/90 天趋势；记录插电时长、充电时段、达到上限时长；支持导出 PNG/CSV；本机存储，最多 730 天，可关闭。
- 验收：健康度下降不制造焦虑文案，只陈述数据与测量日期；换电池/系统重装后检测异常值并标记断点；不读取 iPhone/iPad。

### E. 剪贴板、键盘、用机记录

#### 20. [P0] 剪贴板隐私与保留策略
- 竞品依据：Maccy 忽略密码管理器、本地且不云同步；Maclip 的 2FA 验证码 5 分钟自动删除、按应用规则与保留期；Raycast 加密本地历史；Clip 4 Breakfast 的粘贴前脱敏审阅。
- 0.10.0 现状：最近 50 条文本历史与来源只在内存；已有搜索、来源应用、置顶、复制、删除、清空；默认开启。
- 迭代方案：默认仍为内存 50 条；高级设置可选“本机加密保存”（Keychain 存密钥，AES-GCM 文件/SQLite，保留 20/50/200 条或 1/7/30 天）；跳过密码管理器 bundle id、`org.nspasteboard.concealed` / transient / auto-generated 类型、检测到的一次性验证码/卡号/密码字段（显示“敏感，未保存”并可 5 分钟自动删除）；顶部一键“暂停记录 5 分钟 / 1 小时 / 直到恢复”；清除全部立即覆写/删除缓存。
- 验收：敏感标记跳过有单元测试；持久化文件非明文且 Keychain 不可用则拒绝落盘并说明；导出/备份不包含剪贴板内容；暂停期间不补记。

#### 21. [P1] 剪贴板效率三件套：全局面板、粘贴栈、Snippets
- 竞品依据：Maccy 键盘优先与循环选择、纯文本粘贴；Maclip Paste Stack / Snippets 占位符 / 按应用粘贴规则 / 合并；Paste 多条目粘贴；Raycast 顺序粘贴。
- 0.10.0 现状：只能打开面板后用搜索框复制单条，没有全局面板、顺序粘贴与片段。
- 迭代方案：全局热键打开轻量剪贴板面板（输入即搜、↑↓ 选择、Enter 复制回剪贴板、`⌥Enter` 纯文本、`⌘1–5` 置顶）；粘贴栈：多条按顺序复制到剪贴板，用户按 Return/Tab/Space 逐条粘贴，面板显示进度；Snippets：本地保存常用文本，支持 `{date}`、`{time}`、`{clipboard}` 占位符与缩写展开（可选）。自动粘贴若需要辅助功能，失败时只复制并提示。
- 验收：不污染置顶/循环快捷键；粘贴栈退出即清空状态；Snippets 可关闭且不参与剪贴板历史上传；敏感剪贴板在面板中遮罩预览。

#### 22. [P1] 键盘记录增强：速度、布局、按应用与暂停控制
- 竞品依据：WhatPulse 布局自适应热力图、不存文本的字数统计、暂停采集、按应用窗口统计与排除、导出；Pulse 的 WPM/准确率与排除自动补全污染；Timing 的排除规则。
- 0.10.0 现状：累计阶段、Mac/Windows 热力图、17 项成就、14 个键帽里程碑、周报图；后台统计；支持 `⌘⇧K` 开启/暂停。
- 迭代方案：增加 WPM 与打字节奏（只统计连续输入 3 秒以上的活跃区间，剔除重复键、修饰键与粘贴后的瞬时高峰，界面说明测量口径）；按应用统计按键数（仅前台应用与聚合计数，不读窗口标题/文本）；暂停时长 5 分钟/1 小时/直到恢复；排除应用列表；CSV/JSON 导出（day, keys, active_minutes, wpm, top_keys，不含内容）。
- 验收：不存任何字符/词组/密码；暂停时菜单栏状态项有明确暂停标记且不补记；应用分布只显示应用名与聚合值；现有成就/里程碑/旧档保持兼容，不新增每日目标/打卡/连击。

#### 23. [P1] 用机回顾 2.0：日/周/月/年度 + 多格式导出
- 竞品依据：Timing 的自动时间线与 PDF/XLSX/CSV/HTML 导出；WhatPulse 输入历史分组与导出；Raycast Wrapped 的年度回顾与可复制图片；Hindsight 式“不评判用户，只陈述事实”的回顾语气。
- 0.10.0 现状：键盘记录有可分享周报图片；活动页有今日/应用/网络子页与短曲线，但没有统一“回顾”生成器。
- 迭代方案：在活动页顶部加“生成回顾”入口，选择今日/本周/本月/今年；汇总活跃/空闲、应用用时 Top 5、切换次数、网络用量与断连、CPU 峰值、键盘密度/WPM、电池健康变化、解锁里程碑；输出 PNG/PDF/Markdown/CSV；一键复制 Markdown 摘要；生成前隐私预览，不包含窗口标题、剪贴板内容、SSID。
- 验收：纯本地按需生成；没有数据的日期留空并说明，不做虚假填充；PNG 在日/深两主题一致；导出文件名带日期范围。

### F. 桌面卡片、截图与 Wi-Fi

#### 24. [P1] 桌面卡片自由布局与显示模式
- 竞品依据：Widgetter/WidgetWall 的自由摆放、缩放、置顶；Notch Space 的仅当前 Space / 全部桌面与一键关闭；Raycast Widgets 的缩放、重排、配置；Apple 的桌面小组件不会悬浮在所有窗口之上。
- 0.10.0 现状：5 张 AppKit 非 key 浮动卡；拖拽、22 pt 边缘吸附、位置记忆、全部开关、重置位置；默认全关。
- 迭代方案：四角拖拽缩放（小/中/大/自定）；可选网格吸附；每卡透明度 70–100%；显示层级“普通 / 置顶 / 贴在桌面窗口下方”；“仅当前桌面显示”与“所有桌面”；一键隐藏全部卡片（全局热键可改）；位置锁定；隐藏时保留位置。
- 验收：多显示器/不同缩放坐标正确；隐藏全部时不采样；卡片切换层级不抢焦点；不改成 WidgetKit；系统“减少动态效果”下不执行过渡动画。

#### 25. [P1] 卡片场景预设与“状态胶囊”卡
- 竞品依据：Stats 的模块组合与首次启动预设；iStat Menus 组合菜单栏；Notch Space 的 Dot glance；Widgetter 的系统资源卡。
- 0.10.0 现状：5 张固定类型卡片（系统资源、网络、电池、屏幕、时钟），逐张开关，无预设。
- 迭代方案：预设“专注”“会议”“续航”“极简”一键切换显示哪些卡片；新增紧凑“状态胶囊”卡：一行显示 CPU/内存/网速/电池/风扇，可点开进入全景；卡片刷新节奏随可见性/低电量自动调整。不新增键盘统计卡（保持 0.6 边界）。
- 验收：预设只影响显示与开关，不丢用户自定义位置；状态胶囊在 240 pt 宽仍不截断；无数据字段自动省略。

#### 26. [P2] 菜单栏下方 Glance Bar（实验，默认关）
- 竞品依据：Ice Bar 的独立隐藏区、Bartender 的 Quick Search/Top Shelf、Notch Space 的折叠态 glance。
- 0.10.0 现状：无菜单栏下拉快捷面板。
- 迭代方案：鼠标移到菜单栏或热键唤出菜单栏下方一条紧凑 glance（CPU/内存/风扇/键盘今日计数/2 条置顶剪贴板/最近窗口），移开自动收起；不读取屏幕内容、不需要屏幕录制；自动避开刘海与菜单栏项溢出区；可在设置关闭。
- 验收：不抢当前应用焦点；外接屏不越界；与菜单栏整理箭头不冲突；开启后空闲 CPU 增幅 < 0.1%。

#### 27. [P0] 截图 2.0：截后 HUD、打码/标注、OCR 直复制与文件名模板
- 竞品依据：CleanShot X 的 Quick Access Overlay、标注、OCR、预设、URL Scheme 与 JPEG 质量；Shottr 的可恢复上一张、文件名模板、钉图、OCR/QR、纯本地；Optic 的本地 Vision OCR 与历史。
- 0.10.0 现状：区域/窗口/全屏截图、剪贴板图片读取、钉桌面（最多 5 张，内存）、复制、本机 Vision OCR、全局 `⌥⌘4`；无标注/打码/截后浮层。
- 迭代方案：截图完成后在屏幕角落显示非激活 HUD（复制、钉图、OCR 并复制文本、打码/标注、保存、删除）；区域模式支持“重复上次区域”；标注工具先做马赛克/模糊/矩形/箭头/文字/高亮，导出前把打码压平进像素；文件名模板（`%Y%m%d-%H%M%S` 等）；OCR 自动检测语言并把“复制文字”放到显式按钮，不自动写入剪贴板历史；支持恢复本会话上一张截图（只在内存）。
- 验收：取消/失败不复制旧图；所有图像和文字仅在内存或临时文件并即时清理；无网络请求；钉图超过 5 张时明确提示；`--check` 覆盖取消、OCR 失败与打码导出。

#### 28. [P1] Wi-Fi 实验室 2.0：连接健康、中文建议与诊断报告
- 竞品依据：WiFi Explorer 3.7/3.8 的 Network Insights（安全、弱信号、信道重叠建议）、CSV 导出与 Increase Contrast；NetSpot 的勘测/热图（不照搬其重型模式）。
- 0.10.0 现状：位置测点、校准、log-distance 距离粗估；只读当前连接 RSSI、信道、协商速率；不读热点名。
- 迭代方案：当前连接补充噪声、SNR、PHY 模式（Wi-Fi 4/5/6/7 按可用字段）、频宽、安全类型、链路速率；30 分钟 RSSI/速率曲线与掉线标记；基于阈值给出“弱信号 / 高重传不明显时不臆测 / 信道可能拥挤（需扫描）”等谨慎建议；一键复制诊断文本与导出 CSV（时间、RSSI、噪声、SNR、信道、速率、断连标记）；可选“扫描周边信道占用”仅在用户点击并授予定位权限时读取，只在内存展示、不保存 SSID/BSSID；支持 Increase Contrast。
- 验收：无定位权限时页面无弹窗、其余指标仍可用；诊断报告默认脱敏（不含 SSID、公网 IP、MAC）；断连记录与活动页网络子页一致；不伪造“距离方向”。

### G. 产品体验、工程与分发

#### 29. [P1] 首次启动“场景预设 + 默认开关清单”
- 竞品依据：Stats 首次启动 Preset selector；Ice/Ice 2 的首启权限与 limited mode；Bartender On-Demand。
- 0.10.0 现状：新手设置逐项检查四项权限；默认开关已按用户要求：键盘监听/用机记录/网络历史/断网提示/剪贴板默认开，组件默认全关，菜单栏整理默认关；默认值正确，但用户不知道哪些在记录。
- 迭代方案：新手向导首页加“极简 / 均衡 / 重度”三选一（只调推荐功能开关，四项权限仍全部可选），并在完成页列出“将开启：键盘监听、剪贴板、网络历史…”与“保持关闭：桌面组件、菜单栏整理”；老用户升级不改默认；设置页常驻“当前采集清单”。
- 验收：不改变新装默认值；预设不自动授权；跳过向导后一切保持安全默认；快照覆盖三套预设。

#### 30. [P1] 设置搜索、分区重置与设置导入导出
- 竞品依据：DockDoor 的设置搜索与 JSON 导入导出；Ice/Glacier 的 JSON 配置导入导出；Stats 设置逻辑重写计划。
- 0.10.0 现状：设置页集中主题、点击行为、4 个全局热键、新手权限、活动/网络记录、键盘记录导出/清除；无搜索与整体配置导入。
- 迭代方案：设置页顶部搜索过滤子项并高亮；每个分区加“恢复本区默认”；导出设置 JSON（外观、热键、采样/提醒开关、风扇/卡片位置、菜单栏布局，不含历史数据、剪贴板、键盘原档）；导入前预览差异并原子替换，失败回滚。
- 验收：导入后不覆盖键盘记录与历史档；schema 版本迁移有测试；高风险项（清空、覆盖设置）二次确认；导出文件不含敏感路径与用户名。

#### 31. [P2] 快捷指令 / URL Scheme / 只读 CLI
- 竞品依据：CleanShot X 的 URL Scheme 参数；DockDoor 的 AppleScript 预留屏幕边缘；AlDente/Maccy 的 Shortcuts 动作；Timing 的本地 MCP（菜鱼不引入 AI 代理）。
- 0.10.0 现状：无 URL Scheme 与 Shortcuts 动作；已有 `--check`、`--pond-snapshots` 等自检参数。
- 迭代方案：URL Scheme：`caiyu://command-center`、`caiyu://clipboard`、`caiyu://fan`、`caiyu://wifi`；Shortcuts App Intents：打开页面、开始/暂停键盘记录、获取今日统计摘要（只读）、切换主题；只读 CLI `caiyu --status-json` 供自动化读取；写操作用户确认，不开放“改风扇/清空数据”给无确认自动化。
- 验收：未知 URL 安全忽略；只在主实例执行；CLI JSON 含版本号且不泄露标题/SSID；无网络。

#### 32. [P1] 签名更新、公证与 Homebrew 分发
- 竞品依据：Sparkle 2 的 HTTPS + Developer ID + 公证 + EdDSA 签名更新与签名 feed；Apple 公证要求；Stats/Ice/AlDente/NetSpot 的 Homebrew cask；Ice 2 更新通道；TG Pro 的公证 + Hardened Runtime + 无 tracking 声明。
- 0.10.0 现状：双架构 DMG/ZIP 与 SHA-256；ad-hoc 签名、未公证；无应用内更新检查与 Homebrew cask；README 说明需用户在系统设置允许打开。
- 迭代方案：先做“手动检查更新”（用户点击才访问 GitHub Releases API，展示版本/大小/SHA-256/双语说明，不后台联网）；准备 Developer ID 后：Hardened Runtime + `notarytool` 公证 + `stapler` 装订 DMG；引入 Sparkle 2（若做自动检查必须 opt-in，EdDSA 签名更新包与 appcast，分架构 feed，递增 build number）；提交 Homebrew cask（`brew install --cask caiyu-mac`）；后续加 beta 通道。
- 验收：`codesign --verify --deep --strict`、`spctl -a -vv`、`stapler validate` 通过；更新下载后校验哈希与签名再提示重启；未开启自动检查时零更新网络请求；Release notes 中英双语。

#### 33. [P1] 无障碍、双语与发布物料一致性
- 竞品依据：Ice 2 支持 8 种语言；WiFi Explorer 增加 Contrast 支持、加粗侧栏标题与更清晰连接状态；Stats 隐藏不可用读数；TG Pro 支持包；Marla 的 VoiceOver 标签与键盘导航（App Store 文案）。
- 0.10.0 现状：应用界面中文为主；已遵循“减弱动态效果”；README 中英双语，但应用内、截图与博客术语仍需持续统一。
- 迭代方案：为所有自绘画布、状态项、仪表、热力图、窗口卡补齐 `accessibilityLabel` / `accessibilityValue` / `help`；全键盘焦点环与 Tab 顺序；提升对比度模式；提取 `Localizable.strings` 先做简体中文 + English；为 0.11 新功能同步重拍日/深两主题截图、导览与英文 README；诊断包入口统一到“设置 → 帮助与诊断”。
- 验收：Accessibility Inspector 静态审计 0 个 critical；VoiceOver 能完成首次向导、全景跳转、剪贴板复制、风扇模式查看；中英界面没有未翻译硬编码；截图无旧版本号与旧术语。

---

## 三、0.11.0 建议打包（先做这 10 个 P0）

| 顺序 | 编号 | 内容 | 为什么先做 |
| --- | --- | --- | --- |
| 1 | 1、2 | 菜单栏三分区、拖拽/搜索、拥挤预警与紧凑状态项 | 直接延续用户“菜单栏被遮住/网速条太长”的最高频痛点 |
| 2 | 5 | 全局命令面板 | 把 11 个页面的入口压力降下来，键盘直达所有主功能 |
| 3 | 6、7 | 全景 3.0 可操作预览 + 键盘流 | 全景已有基础，补上预览和“当前桌面”后才是真正好用的调度台 |
| 4 | 11 | 统一提醒中心 | 把已有监控数据变成主动价值，且不增加新权限 |
| 5 | 20 | 剪贴板隐私与保留策略 | 默认开启的功能必须先给用户可暂停、可排除、可加密落盘的信任感 |
| 6 | 16、18 | 风扇曲线 + 电池养护计划/温度提醒 | 硬件控制纵深，直接对应“风扇与电池同级”的产品定位 |
| 7 | 27 | 截图 2.0（HUD/打码/标注/OCR 直复制） | 当前截图工作台最缺“截完就能用”的最后一步 |

## 四、明确不跟进（延续既有边界）

- 不做账号、云同步、遥测、内嵌 AI 或 MCP 代理；不把截图/剪贴板/键盘数据上传。
- 不做内核扩展、常驻特权 helper、自动放电/校准、绕过系统充电上限。
- 不自动批量关窗、不读取网页或窗口正文、不保存窗口标题历史。
- 不做 iOS 端，不把桌面卡片改成 WidgetKit，不内置天气/日历/音乐等重型套件。
- 不伪造 FPS、墙插实时功率、单核温度、Wi-Fi 距离方向。
- 不新增“每日目标/打卡/连击”式键盘统计；键盘记录保持“记录与回看”，不做评判。

---

## 五、参考页面索引

- Ice Release Notes：<https://jordanbaird.github.io/ice-releases/ReleaseNotes.html>
- Ice 2：<https://www.dragonapp.com/ice-2/>
- Ice README 镜像：<https://platform.beeknoee.com/github/jordanbaird/Ice>、<https://project-awesome.org/r/jordanbaird-Ice-1>
- Bartender 6 Release Notes：<https://macbartender.com/Bartender6/release_notes/>
- Six Colors Bartender 6 Pro：<https://sixcolors.com/post/2026/05/bartender-6s-new-pro-feature-turns-the-macbook-notch-into-a-dynamic-peninsula/>
- AltTab Changelog：<https://alt-tab.app/changelog-bare>
- DockDoor Changelog：<https://dockdoor.net/CHANGELOG.html>
- Stats Releases：<https://www.mac-stats.com/releases>、<https://opendmg.app/apps/stats/>
- iStat Menus 7.5 评测与价格：<https://bundl.run/apps/istat-menus>、<https://cindori.com/reviews/best-mac-performance-monitor-apps>
- iStatistica App Store：<https://apps.apple.com/cn/app/istatistica/id1025822138?l=en-GB&mt=12>
- Macs Fan Control：<https://macsfancontrol.net/>、<https://macs-fan-control.com/buy.html>
- TG Pro：<https://www.tunabellysoftware.com/tgpro/>、<https://www.tunabellysoftware.com/tgpro/releasenotes/>、<https://www.tunabellysoftware.com/support/tgpro_tutorial/>
- AlDente：<https://apphousekitchen.com/>、<https://aldente.cn/blog/>
- 电池应用对比：<https://www.turtlebar.app/guides/best-mac-battery-apps>、<https://tendmac.app/vs/aldente>
- Maclip Changelog：<https://www.maclip.cc/changelog>
- 剪贴板对比：<https://pasteapp.io/blog/best-clipboard-manager-for-mac>、<https://clip4breakfast.app/compare>、<https://favtray.com/blog/best-clipboard-managers-mac>
- Raycast Changelog：<https://www.raycast.com/changelog>
- WhatPulse：<https://whatpulse.org/?default=true>、<https://whatpulse.org/blog/2026-07-14-whatpulse-6-3>、<https://whatpulse.org/releasenotes?beta=true&page=3>
- Pulse Typing：<https://pulsetyping.com/ja>
- Timing：<https://timingapp.com/changes>、<https://timingapp.com/features?lang=zh>
- CleanShot X Changelog：<https://cleanshot.com/changelog>
- Shottr：<https://www.shottr.cc/>
- Optic OCR 对比：<https://opticocr.eu/blog/cleanshot-x-alternative-ocr>
- WiFi Explorer Release Notes：<https://www.intuitibits.com/release-notes/wifiexplorer/>
- NetSpot 版本：<https://opennavo.com/apps/netspot/versions>
- 桌面组件：<https://favtray.com/blog/best-mac-widgets-glanceable-apps>、<https://www.notchspace.com/blog/mac-desktop-widgets-notch-space>、<https://setapp.com/how-to/widgets-on-mac>、<https://macplus.pro/aesthetic-widgets-mac.html>
- Sparkle：<https://sparkle-project.org/documentation/>、<https://sparkle-project.org/documentation/publishing/>
- Apple 公证：<https://developer.apple.com/cn/documentation/security/notarizing-macos-software-before-distribution>