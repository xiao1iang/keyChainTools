# UI-REVIEW — keyChainTools 三页 UI 原型（基线 A · 二次迭代）

> 工作树 A（`/impeccable` 设计方向）第二轮迭代。以 A 为视觉基线，吸收 B 的真实访问组展示与独立编辑页。**本分支 `/impl-keychain` 已把钥匙串页接到真实的 `Security.framework` 只读服务**：列表 / 详情 / 密钥按需加载均读取真实 Keychain；`MockData` 仅保留给 Xcode Preview / 截图演示，正常启动不再出现假条目。`Supporting/RoothideCompat.*` 保持原样。

## 0. 本轮（相对首版）改动

1. **修复类型 chip 裁切**：类型筛选从「单行横向滚动」改为**两行 chip 网格**——全部 / 密码 / 网络密码在一行，证书 / 密钥 / 身份在另一行，**六项首屏完整可见**，不再隐藏第 6 项，仍是 iOS 15 兼容的自定义 Capsule 按钮，44pt 命中区。
2. **吸收 B 的真实访问组展示**：列表行 meta 改为 `类型名 · 真实 access group / bundle id · 修改时间`（bundle id 用等宽、middle 截断），例如 `com.tencent.xin`、`ph.telegra.Telegraph`；详情页展示 team 前缀的完整 access group 与 bundle id。数据由 12 条、跨 **9 个真实访问组**组成。
3. **新增独立编辑页**：`KeychainItemEditorView`（新增 / 编辑 Generic Password 表单，mock 保存），从列表 `+` 与详情页「编辑条目」进入；沿用 A 的 teal / 临床仪表语言，不引入 B 的蓝色。
4. **补深色截图**：新增 `03-settings-dark.png`，并确认设置页 footer「keyChainTools · 本地运行，不联网」常驻于 tab bar 之上、不被遮挡。
5. **环境页顶部卡片吸收 B 的绿色处理**：按用户反馈，把 B「当前环境」卡片的配色并入 A——卡片整体改用极淡绿色渐变 wash（`green.opacity(0.12)` → 卡片底）、左侧环境图标改为浅绿圆形底 + 绿色盾牌、`已就绪` 胶囊浅绿底 + 绿对勾、jbroot / 系统 / App 版本行的小图标改为绿色系；保持 A 的排版、字体、圆角、间距与整体 teal 设计语言不变（未采用 B 的蓝色体系）。已重截 `02-environment.png`（浅色）与 `02-environment-dark.png`（深色）。

## 0.1 真实 Keychain 接入（本分支 `/impl-keychain`）

把钥匙串页从 mock 接到真实 `Security.framework`，保留 A 的视觉设计：

- **新增 `Supporting/KeychainService.swift`**：对 `SecItemCopyMatching` / `SecItemAdd` / `SecItemUpdate` / `SecItemDelete` 的 async 包装，所有调用在专用串行后台队列执行。
  - 列表查询五类（Generic / Internet Password、Certificate、Key、Identity），只请求 `kSecReturnAttributes` + `kSecReturnPersistentRef`，**不请求 `kSecReturnData`**；单类失败不影响其它类。
  - 详情点击「显示」时按 persistent ref 单条请求 `kSecReturnData`。
  - 统一 `KeychainError`，保留 OSStatus，用 `SecCopyErrorMessageString` 生成可读文案，并对 `-34018/-25300/-25299/-25308/-25293` 给出建议。
  - `visibleAccessGroups()`：不带 `kSecAttrAccessGroup` 每类查询一次并汇总出现过的组；失败返回空数组并记录日志。
  - `KeychainAttributeMapper` / `KeychainFilter` 为纯逻辑，便于单元测试。
- **`KeychainStore` 改造**：`refresh()` 异步加载真实条目；`delete` / `addGenericPassword` / `updateGenericPassword` 调真实服务，失败经 `@Published var lastError`（含 OSStatus）暴露；正常启动默认空列表，不再注入 `MockData.items`。
- **DEBUG `-seedKeychainDemo`**：真实列表为空且带该参数时，用 `SecItemAdd` 向**本 App 自己的访问组**写入 4 条 Generic Password 样例（service/label 不同），用于模拟器截图；不指定 `kSecAttrAccessGroup`，只落本 App 组。
- **UI**：`KeychainListView` 启动 `await store.refresh()`、支持下拉刷新、真实 `store.items`、空态 / 错误态（显示 OSStatus + 重试）、动态访问组筛选；`KeychainDetailView` 密钥默认打码、点击显示才读取、复制写入 60s 过期的 `UIPasteboard`、30s 自动隐藏、进后台立即隐藏，Certificate / Key / Identity 仅元数据；`KeychainItemEditorView` 接真实写入，访问组只读。
- **Entitlements 清理**：两个 entitlements 增加 `keychain-access-groups = com.xiaoliang.keyChainTools`；移除模板遗留 `aps-environment`、`com.apple.developer.icloud-*`；移除 `Info.plist` 的 `UIBackgroundModes remote-notification`。`Scripts/ldid-sign.sh` 与 RoothideCompat 未改动。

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
├── 环境 EnvironmentView
│   ├── 当前环境卡片（RootHide · backend=roothide · 已就绪 · jbroot/iOS/版本；绿色渐变 wash + 绿色圆形盾牌 + 绿色行图标）
│   ├── Keychain 能力卡片（本 App 组可读写 · 可见访问组 9 个 · 跨组浏览 已声明/待验证）
│   ├── 所有已知类型（5 种，当前项高亮 + 「当前」胶囊）
│   ├── 原始证据（DisclosureGroup）
│   └── 运行时自检（主按钮 + 8 条 PASS/INFO 结果 + 汇总）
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
- **环境**：RootHide · backend=roothide · jbroot `.jbroot-1a2b3c4d5e6f7a8b` · iOS 16.6.1 · App 1.0 (1)；能力「可见访问组 9 个」由数据源派生，与列表一致。
- **自检**：8 条（backend / 启动 / /var/jb INFO / jbroot / libroothide / App Support / Keychain 读写删 / uicache INFO）。
- 时间用手写中文相对时间（刚刚 / N 分钟前 / 小时前 / 昨天 / N 天前）。

## 5. 构建与运行

```sh
xcodebuild -project keyChainTools.xcodeproj -scheme keyChainTools -sdk iphonesimulator \
  -configuration Debug \
  -destination 'platform=iOS Simulator,id=0FDEF200-0133-4DAC-A3E1-F0257EE33F87' \
  -derivedDataPath build/KeychainDD CODE_SIGNING_ALLOWED=NO build

# 截图需要真实 Keychain：用默认签名（Xcode 会 ad-hoc 签入 keychain-access-groups）另建一份：
xcodebuild -project keyChainTools.xcodeproj -scheme keyChainTools -sdk iphonesimulator \
  -configuration Debug \
  -destination 'platform=iOS Simulator,id=0FDEF200-0133-4DAC-A3E1-F0257EE33F87' \
  -derivedDataPath build/KeychainSigned CODE_SIGNING_ALLOWED=YES build

xcrun simctl install 0FDEF200-0133-4DAC-A3E1-F0257EE33F87 build/KeychainSigned/Build/Products/Debug-iphonesimulator/keyChainTools.app
xcrun simctl launch  0FDEF200-0133-4DAC-A3E1-F0257EE33F87 com.xiaoliang.keyChainTools -seedKeychainDemo
xcrun simctl io 0FDEF200-0133-4DAC-A3E1-F0257EE33F87 screenshot build/ui-review/01-keychain.png
```

> ⚠️ 用 `CODE_SIGNING_ALLOWED=NO` 构建出的模拟器 App 完全未签名，`SecItemAdd` 会返回 **OSStatus -34018（A required entitlement isn't present.）**。要真正读写模拟器 Keychain，必须让 App 带上 `keychain-access-groups` 签名（上面的 `CODE_SIGNING_ALLOWED=YES` 构建，或对 `.app` 手工 `codesign --sign - --entitlements …`）。验收的 `CODE_SIGNING_ALLOWED=NO` 构建仅验证可编译。

`-uiPreviewTab keychain|environment|settings` 仅读取启动参数用于截图，不改变正常启动（默认「钥匙串」），不是产品功能。

## 6. 截图

- `/Users/xiaoliang/orca/workspaces/keyChainTools/impl-keychain/build/ui-review/01-keychain.png`（真实读取 4 条 seed 条目 · 1 个访问组 · 浅色）
- `/Users/xiaoliang/orca/workspaces/keyChainTools/impl-keychain/build/ui-review/01-keychain-dark.png`（深色）
- `/Users/xiaoliang/orca/workspaces/keyChainTools/impl-keychain/build/ui-review/01-keychain-empty.png`（无种子时的真实空态）

（截图来自 iPhone 17 · 模拟器，iOS 26.5 / `0FDEF200-0133-4DAC-A3E1-F0257EE33F87`，非真机。）

## 7. 已知限制

- 真实 Keychain 只读已接通（列表 / 详情 / 密钥按需加载 / 访问组探测）；Generic Password 的新增 / 编辑 / 删除也已接真实服务。跨组浏览仍仅在「本 App 访问组」范围内，是否可跨组取决于签名与设备，未在真机验证。
- 模拟器无签名构建（`CODE_SIGNING_ALLOWED=NO`）无法访问 Keychain（OSStatus -34018）；截图使用签名构建。真机需用 `ldid-sign.sh` 正确签入 `keychain-access-groups`。
- 部署目标 iOS 15.0，但截图在 iOS 26.5 模拟器渲染，系统导航栏 / Tab 采用新版（Liquid Glass）外观；代码只使用 iOS 15 可用 API，未用 `NavigationStack` / `NavigationSplitView` / `@Observable` / SwiftData。
- 「环境」页的能力卡仍沿用 `EnvironmentMock`（可见访问组数等为演示值），未接真实运行时统计；钥匙串页的条目 / 访问组数则为真实值。
- 首次启动免责声明弹窗、App 锁真实 LocalAuthentication 等安全行为未接入（PRD P0 安全项，本任务聚焦真实数据接入）。
- iPad 采用单列 `NavigationView(.stack)`，可用但未专门适配。
