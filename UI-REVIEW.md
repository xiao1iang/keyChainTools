# UI-REVIEW — keyChainTools 三页 UI 原型（基线 A · 二次迭代）

> 工作树 A（`/impeccable` 设计方向）第二轮迭代。以 A 为视觉基线，吸收 B 的真实访问组展示与独立编辑页。**钥匙串列表 / 编辑页 / 设置页仍为 UI 原型（mock 数据，不读写真实 Keychain）；「环境」页已在本工作树 `impl-env` 接入真实运行时探测（`EnvironmentProbe` / `EnvironmentSelfCheck`），不再使用 `EnvironmentMock`。** `Supporting/RoothideCompat.*` 保持原样。真实数据来源与截图见第 8 节。

## 0. 本轮（相对首版）改动

1. **修复类型 chip 裁切**：类型筛选从「单行横向滚动」改为**两行 chip 网格**——全部 / 密码 / 网络密码在一行，证书 / 密钥 / 身份在另一行，**六项首屏完整可见**，不再隐藏第 6 项，仍是 iOS 15 兼容的自定义 Capsule 按钮，44pt 命中区。
2. **吸收 B 的真实访问组展示**：列表行 meta 改为 `类型名 · 真实 access group / bundle id · 修改时间`（bundle id 用等宽、middle 截断），例如 `com.tencent.xin`、`ph.telegra.Telegraph`；详情页展示 team 前缀的完整 access group 与 bundle id。数据由 12 条、跨 **9 个真实访问组**组成。
3. **新增独立编辑页**：`KeychainItemEditorView`（新增 / 编辑 Generic Password 表单，mock 保存），从列表 `+` 与详情页「编辑条目」进入；沿用 A 的 teal / 临床仪表语言，不引入 B 的蓝色。
4. **补深色截图**：新增 `03-settings-dark.png`，并确认设置页 footer「keyChainTools · 本地运行，不联网」常驻于 tab bar 之上、不被遮挡。
5. **环境页顶部卡片吸收 B 的绿色处理**：按用户反馈，把 B「当前环境」卡片的配色并入 A——卡片整体改用极淡绿色渐变 wash（`green.opacity(0.12)` → 卡片底）、左侧环境图标改为浅绿圆形底 + 绿色盾牌、`已就绪` 胶囊浅绿底 + 绿对勾、jbroot / 系统 / App 版本行的小图标改为绿色系；保持 A 的排版、字体、圆角、间距与整体 teal 设计语言不变（未采用 B 的蓝色体系）。已重截 `02-environment.png`（浅色）与 `02-environment-dark.png`（深色）。

## 1. 设计方向 / 视觉决策

**模式：Operate**（扫描 → 定位 → 清理）。精度与克制，结构/导航/交互遵循 Apple HIG，品牌只通过 tint、字重、间距、状态色表达。

**物理场景：** 安全向高级用户，夜里在昏暗房间解锁越狱 iPhone 检查钥匙串——界面像一台临床仪表，冷静、精确、可读。完整支持浅色 / 深色两套外观，全用系统语义色自适应。

**色彩策略：克制（Restrained）。** 中性系统底 + 唯一交互 tint「验真青」teal（浅色 `#0A7D70` / 深色 `#2FD9C4`，写入 `AccentColor` 资产双外观）。状态色独立且仅作语义：PASS 绿 / FAIL 红 / INFO 蓝 / WARN 橙，**图标 + 文字双编码**。类型色：密码=青、网络密网=蓝、证书=绿、密钥=橙、身份=紫。环境页「当前环境」卡片另用极淡**环境状态绿**渐变 wash + 绿色盾牌 / 行图标 / 已就绪胶囊，表达「环境就绪」，与交互 teal 并存。

**字体：** 系统 SF Pro，全部 Dynamic Type 文本样式；路径 / jbroot / access group / bundle id / OSStatus 等等宽，仅用于「证据」数据。

### 方向契约（direction contract）

- **THESIS：** 把钥匙串检查做成一台可读的临床仪表——精度与克制，而非消费级热闹或调试日志堆叠。
- **OWN-WORLD：** 系统语义中性底 + 唯一 teal tint + 等宽访问组「证据」+ 图标/文字双编码状态胶囊 + 16pt 连续圆角卡片，移除内容后仍可一眼认出。
- **STORY：** 打开即知「当前环境 + Keychain 能力」；进钥匙串按类型 / 访问组 / 搜索快速定位，看到条目真实归属的访问组；危险动作用锁与二次确认把关。
- **FIRST VIEWPORT：** 钥匙串大标题 + 搜索抽屉 + 「12 个条目 · 9 个访问组 / 只读」摘要 + 两行六项类型 chip 网格 + 访问组菜单 + 首屏条目列表（类型 tile / 主副标题 / 等宽 bundle id / 修改时间）。
- **FORM：** 原生 HIG 结构（TabView + NavigationView + List/Form/ScrollView）；signature 互动为「锁图标切换只读↔编辑」。
- **FINISH：** `unreviewed and undocumented is unfinished`；本构建以本文件 + 截图 + 模拟器验证收尾。

## 2. 页面结构

```text
RootTabView (TabView)
├── 钥匙串 KeychainListView (默认)
│   ├── 摘要（条目数 · 访问组数 + 只读/编辑 pill）
│   ├── 类型 chip 两行网格：全部/密码/网络密码 · 证书/密钥/身份
│   ├── 访问组 Menu（9 个真实访问组：微信/小红书/淘宝/抖音/Telegram/GitHub/支付宝/系统钥匙串/本 App）
│   ├── 条目 List（类型 tile · 主标题 · account · 真实 bundle id · 时间 · 可能残留/类型 badge）
│   │   └── KeychainDetailView（属性表：完整 access group + bundle id · 密钥打码/显示/复制 · 编辑条目 · 删除二次确认）
│   └── 空态（无条目 / 无搜索结果 / 筛选无结果）
├── KeychainItemEditorView（独立表单页：新增 / 编辑 Generic Password）
├── 环境 EnvironmentView（真实运行时探测）
│   ├── 当前环境卡片（activeKind · backend · jbroot/iOS/App 版本；绿色渐变 wash + 绿色圆形盾牌 + 绿色行图标；stub/普通环境显示「普通环境」，不显示「已就绪」）
│   ├── Keychain 能力卡片（本 App 组 可读写/失败 · 可见访问组 真实枚举/待验证 · 跨组浏览）
│   ├── 所有已知类型（5 种 EnvironmentKind，当前项高亮 + 「当前」胶囊）
│   ├── 原始证据（DisclosureGroup：bundle path / jbroot / libroothide / entitlements 摘要）
│   └── 运行时自检（主按钮 running 态 + 8 条真实 PASS/FAIL/INFO + 汇总）
└── 设置 SettingsView (Form inset grouped)
    ├── 安全（App 锁 / 剪贴板 60s / 密钥 30s / 后台遮罩）
    ├── 诊断（运行自检 / 导出诊断报告 / 查看操作记录）
    ├── 文档（RootHide / TrollStore / Sileo）
    ├── 关于（版本 1.0 (1) / 开源许可 / 免责声明）
    ├── 危险操作（清空剪贴板 / 重置设置，destructive + 确认）
    └── footer：keyChainTools · 本地运行，不联网（常驻于 tab bar 上方，不被遮挡）
```

## 3. 关键状态

- **只读 ↔ 编辑**：工具栏锁图标切换；进入编辑需确认 alert；只读时 `+` 禁用并带 accessibility hint；摘要 pill 显示「只读 / 编辑中」。
- **搜索**：`.searchable`（navigationBarDrawer always），占位「搜索 service、account 或标签」，匹配 title/service/account/label/accessGroup/accessGroupFull/类型/App 名；有筛选时出现「重置」。
- **类型筛选**：两行六项 chip，全部首屏可见；选中 teal 填充。
- **访问组筛选**：`Menu` 列出 9 个真实访问组（显示「App 名 · bundle id」），可组合；摘要与能力卡同源。
- **新增 / 编辑**：新增需 service+account+password；编辑时 password 留空表示不修改（mock）；访问组只读为本 App 组；保存后列表 / 详情实时刷新。
- **空态**：区分无条目 / 搜索无结果 / 筛选无结果。
- **自检状态**：PASS / FAIL / INFO 三态组件齐备（mock 6 PASS + 2 INFO；FAIL 样式备用）。
- **深色模式**：全套语义色自适应，已截图验证；设置 footer 不被 tab bar 遮挡。
- **点击区** 44pt；状态不只靠颜色；图标按钮均带 accessibility label。iPad 单列 `NavigationView(.stack)`，不崩溃。

## 4. Mock 数据说明

- **12 条 / 9 个访问组**，每条带真实 bundle 风格 access group + team 前缀完整 id：
  - 微信（com.tencent.xin）、小红书（com.xingin.discover）、淘宝（com.taobao.taobao）、抖音（com.ss.iphone.ugc.Aweme）、Telegram（ph.telegra.Telegraph）、GitHub（com.github.stormbreaker · 可能残留）、支付宝（com.alipay.iphoneclient）、设备证书（com.apple.security）、会话密钥（本 App 组）、微信网页登录（com.tencent.xin）、Apple ID 身份（com.apple.security）、小红书 Token（com.xingin.discover · 可能残留）。
  - 5 种类型全覆盖：Generic / Internet / Certificate / Key / Identity。
- **环境（现已改为真实探测，见第 8 节）**：以上 mock 环境值（RootHide / roothide / jbroot）只保留在 `KeychainMock.swift` 的 `EnvironmentMock` 中作为历史数据，环境页已不再引用；真实值来自 `EnvironmentProbe.current()`。
- **自检（现已真实）**：环境页「运行自检」调用 `EnvironmentSelfCheck.run(probe:)`，8 条结果为模拟器 / 真机的实时结果（见第 8 节）。
- 时间用手写中文相对时间（刚刚 / N 分钟前 / 小时前 / 昨天 / N 天前）。

## 5. 构建与运行

```sh
xcodebuild -project keyChainTools.xcodeproj -scheme keyChainTools -sdk iphonesimulator \
  -configuration Debug \
  -destination 'platform=iOS Simulator,id=DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3' \
  -derivedDataPath build/UIDD CODE_SIGNING_ALLOWED=NO build

xcrun simctl install DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3 build/UIDD/Build/Products/Debug-iphonesimulator/keyChainTools.app
xcrun simctl launch  DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3 com.xiaoliang.keyChainTools -uiPreviewTab environment

xcrun simctl io DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3 screenshot build/ui-review/02-environment.png
```

`-uiPreviewTab keychain|environment|settings` 仅读取启动参数用于截图，不改变正常启动（默认「钥匙串」），不是产品功能。

## 6. 截图

- `/Users/xiaoliang/orca/workspaces/keyChainTools/ui-a-impeccable/build/ui-review/01-keychain.png`
- `/Users/xiaoliang/orca/workspaces/keyChainTools/impl-env/build/ui-review/02-environment.png`（真实探测，`impl-env`）
- `/Users/xiaoliang/orca/workspaces/keyChainTools/ui-a-impeccable/build/ui-review/03-settings.png`
- `/Users/xiaoliang/orca/workspaces/keyChainTools/ui-a-impeccable/build/ui-review/01-keychain-dark.png`
- `/Users/xiaoliang/orca/workspaces/keyChainTools/impl-env/build/ui-review/02-environment-dark.png`（真实探测，`impl-env`）
- `/Users/xiaoliang/orca/workspaces/keyChainTools/ui-a-impeccable/build/ui-review/03-settings-dark.png`

（截图来自 iPhone 17 Pro 模拟器，iOS 26.5 / `DD3A0233-...`，非真机。环境页两张截图来自 `impl-env` 真实探测构建，模拟器显示「普通 App · backend=stub」。）

## 7. 已知限制

- 钥匙串列表 / 编辑 / 设置仍为 UI 原型（无真实 Keychain 服务、无网络）；「导出 / 删除 / 新增 / 编辑」仍是视觉与流程演示（本地内存态，可增删改但不持久化）。**环境页已接入真实探测与真实 Keychain 自检**（本工作树唯一真实部分）。
- 部署目标 iOS 15.0，但截图在 iOS 26.5 模拟器渲染，系统导航栏 / Tab 采用新版（Liquid Glass）外观；代码只使用 iOS 15 可用 API，未用 `NavigationStack` / `NavigationSplitView` / `@Observable` / SwiftData。
- 首次启动免责声明弹窗、App 锁真实 LocalAuthentication、剪贴板过期等安全行为未接入（PRD 的 P0 安全项，本任务只做界面）。
- 访问组「可见 9 个」与「跨组浏览 已声明 / 待验证」并存：即已能读到多个组、但更广的通配跨组能力仍标注待真机验证，与 PRD 的风险口径一致。**（此条为钥匙串列表 mock 的说明；环境页的访问组数字已改为真实枚举或在权限不足时显示「待验证」。）**
- iPad 采用单列 `NavigationView(.stack)`，可用但未专门适配。

## 8. 环境页真实探测接入（本工作树 `impl-env`）

### 8.1 数据来源

- **新增文件**：`keyChainTools/Supporting/EnvironmentProbe.swift`、`keyChainTools/Supporting/EnvironmentSelfCheck.swift`，从 `env-probe` 分支移植并适配：
  - 保留对 simulator / stub 环境的全部防御性处理（不假设越狱存在，任何探测失败都降级为诊断值，不崩溃）。
  - `EnvironmentSelfCheck` 的状态枚举改名 `EnvCheckStatus`，避免与设计系统 `Theme.CheckStatus` 重名冲突；UI 层做一次映射用于 `StatusBadge`。
  - `EnvironmentProbe` 新增 `libroothidePath` / `libroothideExists` / `entitlementsSummary` 三个证据字段：`jbroot("/usr/lib/libroothide.dylib")` 真实解析并检查存在；entitlements 在设备构建经 `SecTask*`（`dlsym` 动态解析，绝不硬链私有符号）读取真实 key，模拟器则如实标注「无签名 entitlements」。
- **改造 `keyChainTools/UI/EnvironmentView.swift`**：改为读取 `EnvironmentProbe.current()` 与 `EnvironmentSelfCheck`，**不再引用 `EnvironmentMock`**；视觉语言（绿色渐变 Hero、绿色盾牌、绿色胶囊 / 行图标、卡片 / 间距 / 圆角）沿用 A 基线不变。
- **未改动**：Keychain 列表 / 详情 / 编辑页 / 设置页（另一工作树接 Keychain 服务）。

### 8.2 真实数据映射

| 区块 | 真实来源 |
| --- | --- |
| Hero 卡片 | `activeKind` · `backend` · `jbrootPath` · `iosVersion` · `appVersion`/`appBuild`（绿色渐变 / 盾牌 / 行图标沿用 A） |
| 状态胶囊 | RootHide / Dopamine / Rootful → 「已就绪」；TrollStore → 「TrollStore」；`stub` / 普通 App → 「普通环境」（灰色，**不显示「已就绪」**） |
| Keychain 能力 | `EnvironmentSelfCheck.keychainCheck()`（真实 `SecItemAdd/CopyMatching/Delete`）→ 本 App 组 可读写 / 失败；`scanVisibleAccessGroups()` 真实枚举可见访问组数量，失败显示「待验证」 |
| 所有已知类型 | `EnvironmentKind.displayOrder` 全 5 类，`activeKind` 决定「当前」高亮 |
| 原始证据 | `bundlePath` / `jbrootPath` / `libroothide` 路径与存在性 / `entitlementsSummary` |
| 运行时自检 | `EnvironmentSelfCheck.run(probe:)` 8 项真实 PASS/FAIL/INFO + 汇总；按钮带 running 态 |

Footer 说明由「环境信息为本地 mock 数据」改为「**环境信息来自本地运行时探测。**」

### 8.3 构建 / 运行 / 截图

构建命令（验收口径）：

```sh
xcodebuild -project keyChainTools.xcodeproj -scheme keyChainTools -sdk iphonesimulator \
  -configuration Debug \
  -destination 'platform=iOS Simulator,id=DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3' \
  -derivedDataPath build/EnvDD CODE_SIGNING_ALLOWED=NO build
```

运行 / 截图（`-uiPreviewTab` 跳页、`-uiRunSelfCheck` 自动跑自检，均为 **仅截图用的启动参数，不是产品功能**，且不改变正常启动）：

```sh
xcrun simctl install  DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3 build/EnvDD/Build/Products/Debug-iphonesimulator/keyChainTools.app
xcrun simctl ui       DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3 appearance light
xcrun simctl launch   DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3 <BundleID> -uiPreviewTab environment -uiRunSelfCheck
xcrun simctl io       DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3 screenshot build/ui-review/02-environment.png
# 深色：appearance dark 后重新 launch 再截图 02-environment-dark.png
```

- 截图：`/Users/xiaoliang/orca/workspaces/keyChainTools/impl-env/build/ui-review/02-environment.png`、`02-environment-dark.png`。

### 8.4 模拟器实测结果（iPhone 17 Pro · iOS 26.5 · `DD3A0233-...`，`CODE_SIGNING_ALLOWED=NO`）

- **activeKind = 普通 App，backend = stub，jbroot = 无（非 RootHide），iOS 26.5.0，App 1.0 (1)**。
- **运行时自检（真实）**：
  - PASS：RoothideCompat backend 可调用（backend = stub）、App 自身可启动、Application Support 写入/读回/删除。
  - INFO：`/var/jb 可读（Dopamine）`（不适用）、`jbroot 可读（RootHide）`（stub 不适用）、`jbroot("/usr/lib/libroothide.dylib") 存在`（非 RootHide）、`uicache 是否存在`（未找到，可忽略）。
  - FAIL：**Keychain 写入/读回/删除 — `SecItemAdd` 失败：OSStatus -34018（A required entitlement isn't present.）**。原因：验收构建为 `CODE_SIGNING_ALLOWED=NO` 的**未签名** app，缺少 `keychain-access-groups` / `application-identifier`，`securityd` 拒绝访问。属预期且如实显示，未用 mock 掩盖。
- 因此模拟器上 Keychain 能力卡显示「本 App 组：失败」「可见访问组：待验证」——均来自真实探测，非 mock 数字。

### 8.5 已知限制（环境页）

- 在**未签名模拟器构建**上，Keychain 自检按预期返回 `-34018`；只有在正确签入 `keychain-access-groups` 的设备构建（ldid / TrollStore 正确签名）上才会 PASS。本次未在真机验证该 PASS 路径。
- `entitlementsSummary` 在设备构建经运行时 `SecTask*` 读取；该私有接口若不可用会降级为基于 `embedded.mobileprovision` 的存在性说明，不崩溃。
- 环境页的「可见访问组」数量受当前签名可见范围限制（模拟器未签名时为「待验证」）；跨组通配能力仍需真机验证（与 PRD 风险口径一致）。
