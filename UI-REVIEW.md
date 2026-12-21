# keyChainTools UI 现状（main）

> 当前 `main` 已合并 A 的 UI 基线、真实环境探测（`impl-env`）和真实 Keychain 服务（`impl-keychain`）。
> A 的视觉设计仍以 `DESIGN.md` 为准；本文件记录当前实现状态、截图和已知限制。

## 1. 已完成

### 三 Tab UI（A 基线）

- `RootTabView`：钥匙串 / 环境 / 设置 三个一级 Tab。
- 视觉语言：teal 主色、系统语义色、SF Symbols、Dynamic Type、深色模式、16pt 圆角卡片、44pt 点击区。
- 环境页顶部「当前环境」卡片：淡绿色渐变 wash + 绿色盾牌 + 浅绿状态胶囊 + 绿色行图标。
- 设置页仍为 UI 原型（开关 / 菜单 / 文档入口）。

### 真实环境探测（`impl-env`）

- `keyChainTools/Supporting/EnvironmentProbe.swift`
- `keyChainTools/Supporting/EnvironmentSelfCheck.swift`
- `EnvironmentView` 使用 `EnvironmentProbe.current()` 与 `EnvironmentSelfCheck.run(probe:)`，不再引用 `EnvironmentMock`。
- 覆盖 RootHide / Dopamine Rootless / Rootful / TrollStore / 普通 App；stub / 普通环境显示「普通环境」，不伪称「已就绪」。
- 8 项自检真实执行：backend、App 启动、`/var/jb`、jbroot、libroothide、Application Support、Keychain 读写删、uicache。
- 证据区读取 bundle path、jbroot、libroothide、entitlements 摘要。

### 真实 Keychain 服务（`impl-keychain`）

- `keyChainTools/Supporting/KeychainService.swift`：`SecItemCopyMatching` / `SecItemAdd` / `SecItemUpdate` / `SecItemDelete` 的 async 封装，所有 Security 调用在专用后台队列执行。
- 五类条目：Generic Password、Internet Password、Certificate、Key、Identity；列表只取 attributes + persistent ref，不取 secret data。
- 详情页点击「显示」时才按 persistent ref 加载 secret；复制使用 60 秒过期的 `UIPasteboard`，显示 30 秒后自动隐藏，进后台立即隐藏。
- Generic Password 新增 / 编辑 / 删除已接真实服务；`KeychainStore` 通过 `lastError` 暴露 OSStatus 与可读说明。
- `visibleAccessGroups()` 通过实际查询聚合可见访问组。
- DEBUG `-seedKeychainDemo`：仅当真实列表为空且带该参数时，向本 App 访问组写入 4 条演示条目，用于模拟器截图；正常启动不注入 mock 条目。
- entitlements 已加入 `keychain-access-groups`，并移除模板遗留的 `aps-environment`、`com.apple.developer.icloud-*` 与 `UIBackgroundModes remote-notification`。

## 2. 截图

### 设计基线（A，commit d71ef16）

- `/Users/xiaoliang/orca/workspaces/keyChainTools/ui-a-impeccable/build/ui-review/01-keychain.png`
- `/Users/xiaoliang/orca/workspaces/keyChainTools/ui-a-impeccable/build/ui-review/02-environment.png`
- `/Users/xiaoliang/orca/workspaces/keyChainTools/ui-a-impeccable/build/ui-review/03-settings.png`
- 深色：`01-keychain-dark.png`、`02-environment-dark.png`、`03-settings-dark.png`

### 真实环境探测（`impl-env`）

- `/Users/xiaoliang/orca/workspaces/keyChainTools/impl-env/build/ui-review/02-environment.png`
- `/Users/xiaoliang/orca/workspaces/keyChainTools/impl-env/build/ui-review/02-environment-dark.png`
- 模拟器显示真实「普通 App / backend=stub / iOS 26.5」；Keychain 自检在未签名构建返回 `-34018`，为预期。

### 真实 Keychain 读取（`impl-keychain`，签名构建 + seed）

- `/Users/xiaoliang/orca/workspaces/keyChainTools/impl-keychain/build/ui-review/01-keychain.png`（4 条 seed 条目 · 1 个访问组 · 浅色）
- `/Users/xiaoliang/orca/workspaces/keyChainTools/impl-keychain/build/ui-review/01-keychain-dark.png`
- `/Users/xiaoliang/orca/workspaces/keyChainTools/impl-keychain/build/ui-review/01-keychain-empty.png`（无种子空态）

## 3. 构建与运行

```sh
# 普通编译（模拟器不验证 Keychain 读写）
xcodebuild -project keyChainTools.xcodeproj -scheme keyChainTools -sdk iphonesimulator \
  -configuration Debug \
  -destination 'platform=iOS Simulator,id=DD3A0233-02F2-4AF5-9FFC-B0F8B53488F3' \
  -derivedDataPath build/MainDD CODE_SIGNING_ALLOWED=NO build

# 需要真实 Keychain 时使用签名构建
xcodebuild -project keyChainTools.xcodeproj -scheme keyChainTools -sdk iphonesimulator \
  -configuration Debug \
  -destination 'platform=iOS Simulator,id=0FDEF200-0133-4DAC-A3E1-F0257EE33F87' \
  -derivedDataPath build/KeychainSigned CODE_SIGNING_ALLOWED=YES build
```

`-uiPreviewTab keychain|environment|settings` 与 `-seedKeychainDemo` 仅用于调试 / 截图，不改变正常启动。

## 4. 已知限制

- 未签名模拟器构建访问 Keychain 会返回 `errSecMissingEntitlement`（-34018）；真实读写必须使用带 `keychain-access-groups` 的签名构建，真机需用 `ldid-sign.sh` 正确签名。
- 跨组浏览仍取决于签名与设备环境，未在真机验证；当前模拟器截图只有本 App 访问组。
- 设置页仍是 UI 原型：App 锁、剪贴板过期、后台遮罩、诊断导出等尚未接真实逻辑。
- 首次启动免责声明弹窗未接入。
- `EnvironmentMock` 仍保留在 `KeychainMock.swift` 中供 SwiftUI Preview / 截图参考，但运行时环境页不再引用；正常启动也不会显示 mock 条目。
- 部署目标 iOS 15.0，截图在 iOS 26.5 模拟器渲染，Liquid Glass 外观不代表 iOS 15 真机；iPad 为单列布局，未专门适配。
