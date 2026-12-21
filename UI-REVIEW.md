# UI-REVIEW — keyChainTools 三页 UI 原型

> 工作树 A（`/impeccable` 设计方向）。本文件说明设计决策、页面结构、关键状态、mock 数据、构建与截图，以及已知限制。全部为 UI 原型：仅 mock 数据，不调用 `Security.framework`，不读写真实 Keychain，保持 `Supporting/RoothideCompat.*` 原样。

## 1. 设计方向 / 视觉决策

**模式：Operate**（用户完成任务：扫描 → 定位 → 清理）。Operate 的野心体现为精度与克制，结构/导航/交互严格遵循 Apple HIG，品牌只通过 tint、字重、间距、状态色表达。明确拒绝「营销页 / 卡片墙 / 大数字英雄区」。

**物理场景：** 安全向高级用户，夜里在昏暗房间解锁越狱 iPhone，检查 App 偷偷写入了什么。界面应像一台临床仪表——冷静、精确、可读。因此完整支持系统浅色 / 深色两套外观，全部用系统语义色自适应。

**色彩策略：克制（Restrained）。** 中性系统底 + 唯一交互 tint「验真青」teal（浅色 `#0A7D70` / 深色 `#2FD9C4`，写入 `AccentColor` 资产，双外观）。状态色独立且仅作语义：PASS 绿 / FAIL 红 / INFO 蓝 / WARN 橙，**永远图标 + 文字**（等宽英文 token + 中文行标题），不靠纯颜色。

**字体：** 系统 SF Pro，全部 Dynamic Type 文本样式，无硬编码字号；只有路径 / jbroot / access group / OSStatus 等「证据」用等宽，且只用于数据。

### 方向契约（direction contract）

- **THESIS：** 把钥匙串检查做成一台可读的临床仪表——精度与克制，而不是消费级 App 的热闹或开发者调试日志的堆叠。
- **OWN-WORLD：** 系统语义中性底 + 唯一 teal tint + 等宽证据 + 图标/文字双编码的状态胶囊 + 16pt 连续圆角卡片，移除内容后仍可一眼认出。
- **STORY：** 打开即知道「当前环境 + Keychain 能力」；进钥匙串能按类型 / 访问组快速定位；危险动作用锁与二次确认把关。
- **FIRST VIEWPORT：** 钥匙串大标题 + 搜索抽屉 + 「N 个条目 · M 个访问组 / 只读」摘要 + 六段类型 chip + 访问组菜单 + 首屏条目列表（类型 tile / 主副标题 / 组短名 / 修改时间）。
- **FORM：** 原生 HIG 结构（TabView + NavigationView + List/Form/ScrollView），非「发明导航」；signature 互动为「锁图标切换只读↔编辑」。
- **FINISH：** `unreviewed and undocumented is unfinished`；本构建以本文件 + 截图 + 模拟器验证收尾。

## 2. 页面结构

```text
RootTabView (TabView)
├── 钥匙串 KeychainListView (默认)
│   ├── 摘要（条目数 · 访问组数 + 只读/编辑 pill）
│   ├── 类型 chip：全部/密码/网络密码/证书/密钥/身份
│   ├── 访问组 Menu：全部访问组 / 本 App / 腾讯组 / 阿里组
│   ├── 条目 List（类型 tile · 主标题 · account · 组短名 · 时间 · 可能残留/类型 badge）
│   │   └── KeychainDetailView（属性表 · 密钥打码/显示/复制 · 编辑模式删除二次确认）
│   └── 空态（无条目 / 无搜索结果 / 筛选无结果，分别给不同文案 + 恢复操作）
├── 环境 EnvironmentView
│   ├── 当前环境卡片（RootHide · backend=roothide · 已就绪 · jbroot/iOS/版本）
│   ├── Keychain 能力卡片（本 App 组可读写 · 可见访问组 3 · 跨组浏览 已声明/待验证）
│   ├── 所有已知类型（5 种，当前项高亮 + 「当前」胶囊）
│   ├── 原始证据（DisclosureGroup：bundle path / jbroot / libroothide / entitlements）
│   └── 运行时自检（主按钮 + 8 条 PASS/INFO 结果 + 汇总）
└── 设置 SettingsView (Form inset grouped)
    ├── 安全（App 锁 / 剪贴板 60s / 密钥 30s / 后台遮罩）
    ├── 诊断（运行自检 / 导出诊断报告 / 查看操作记录）
    ├── 文档（RootHide / TrollStore / Sileo）
    ├── 关于（版本 1.0 (1) / 开源许可 / 免责声明）
    ├── 危险操作（清空剪贴板 / 重置设置，均 destructive + 确认）
    └── footer：keyChainTools · 本地运行，不联网
```

## 3. 关键状态

- **只读 ↔ 编辑**：工具栏锁图标切换；进入编辑需确认 alert；只读时 `+` 禁用并带 accessibility hint；摘要 pill 显示「只读 / 编辑中」。
- **搜索**：`.searchable`（navigationBarDrawer always），占位「搜索 service、account 或标签」，匹配 title/service/account/label/类型/组；有筛选时出现「重置」。
- **类型 / 访问组筛选**：横向 chip + Menu，可组合；摘要数字随筛选实时更新。
- **空态**：区分「无任何条目」「搜索无结果」「筛选无结果」。
- **自检状态**：PASS / FAIL / INFO 三态组件齐备（当前 mock 为 6 PASS + 2 INFO；FAIL 样式已实现备用）；「运行自检」按钮有 running 态。
- **深色模式**：全套语义色自适应，已截图验证。
- **点击区**：图标按钮与行 ≥ 44pt；状态不只靠颜色；图标按钮均有 accessibility label。
- **iPad**：每个 Tab 内 `NavigationView(.stack)`，单列布局，不崩溃。

## 4. Mock 数据说明

- **钥匙串**：12 条，覆盖 5 种类型（Generic ×7 / Internet ×2 / Certificate ×1 / Key ×1 / Identity ×1），分布在 3 个访问组（本 App / 腾讯组 / 阿里组）。`GitHub` 标记「可能残留」。含微信 / 小红书 / 淘宝 / 抖音 / Telegram / GitHub / 支付宝等真实感条目。
- **环境**：RootHide · backend=roothide · jbroot `.jbroot-1a2b3c4d5e6f7a8b` · iOS 16.6.1 · App 1.0 (1)；能力：本 App 组可读写、可见访问组 3、跨组浏览「已声明 / 待验证」。
- **自检**：8 条 —— backend 可调用 PASS、App 自身可启动 PASS、/var/jb 可读 INFO、jbroot 可读 PASS、libroothide 存在 PASS、Application Support 读写 PASS、Keychain 写入/读回/删除 PASS、uicache 存在 INFO。
- 时间统一用手写中文相对时间（刚刚 / N 分钟前 / N 小时前 / 昨天 / N 天前），避免模拟器语言导致日期变英文。

## 5. 构建与运行

```sh
# 构建（worktree 根）
xcodebuild -project keyChainTools.xcodeproj -scheme keyChainTools -sdk iphonesimulator \
  -configuration Debug \
  -destination 'platform=iOS Simulator,id=DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3' \
  -derivedDataPath build/UIDD CODE_SIGNING_ALLOWED=NO build

# 安装 / 启动（可用 -uiPreviewTab keychain|environment|settings 直达某个 Tab）
xcrun simctl install DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3 build/UIDD/Build/Products/Debug-iphonesimulator/keyChainTools.app
xcrun simctl launch  DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3 com.xiaoliang.keyChainTools -uiPreviewTab environment

# 截图
xcrun simctl io DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3 screenshot build/ui-review/02-environment.png
```

`-uiPreviewTab` 仅读取启动参数用于截图，不改变正常启动（默认进入「钥匙串」），不是产品功能。

## 6. 截图

- `/Users/xiaoliang/orca/workspaces/keyChainTools/ui-a-impeccable/build/ui-review/01-keychain.png`
- `/Users/xiaoliang/orca/workspaces/keyChainTools/ui-a-impeccable/build/ui-review/02-environment.png`
- `/Users/xiaoliang/orca/workspaces/keyChainTools/ui-a-impeccable/build/ui-review/03-settings.png`
- 附加：`.../01-keychain-dark.png`、`.../02-environment-dark.png`

（截图来自 iPhone 17 Pro 模拟器，iOS 26.5 / `DD3A0233-...`，非真机。）

## 7. 已知限制

- 纯 UI 原型：无真实 Keychain、无环境探测、无网络；「运行自检 / 导出 / 删除 / 新增」等为视觉与流程演示（本地内存态，可增删但不持久化）。
- 类型 chip 为横向滚动，第 6 类「身份」默认部分可见，需横向滑动查看（截图中可见其露出边缘，提示可滚动）。
- 部署目标 iOS 15.0，但截图在 iOS 26.5 模拟器渲染，系统导航栏 / Tab 采用新版（Liquid Glass）外观；代码只使用 iOS 15 可用 API，未使用 `NavigationStack` / `NavigationSplitView` / `@Observable` / SwiftData。
- 首次启动免责声明弹窗、App 锁真实 LocalAuthentication、剪贴板过期等安全行为未接入（PRD 的 P0 安全项，本任务只做界面）。
- iPad 采用单列 `NavigationView(.stack)`，可用但非专门适配。
