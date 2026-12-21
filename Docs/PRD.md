# keyChainTools 产品需求文档（PRD）

| 项目 | 内容 |
| --- | --- |
| 文档版本 | v0.1（草案） |
| 更新日期 | 2026-12-21 |
| 产品名称 | keyChainTools（中文名暂定：钥匙串工具箱） |
| 目标版本 | 1.0（MVP） |
| 文档状态 | 待评审 |
| 关联文档 | [RootHide / Xcode 运行说明](./Roothide-Xcode.md) · [TrollStore](./TrollStore.md) · [Sileo / Debian](./Debian.md) |

---

## 0. 结论摘要

- **现状**：RootHide 运行时兼容层、ldid 签名、TrollStore TIPA、Sileo deb 三条发布链路已基本打通；但 App 本体仍是 Xcode 模板的 `Items` 增删列表，与 `keyChainTools` 这个名称没有关系。
- **产品判断**：把 keyChainTools 定义为「iOS 越狱 / TrollStore 环境下的本地钥匙串（Keychain）检查与清理工具」，优先解决三个问题：看清当前运行环境、看清钥匙串条目、安全清理残留条目。
- **MVP 范围**：环境检测 + 钥匙串只读浏览（搜索 / 筛选 / 详情 / 密钥查看）+ 单项删除 + Generic Password 新增与编辑 + 安全设置 + 诊断。
- **最大技术风险**：iOS 13.5 起 `securityd` 不再接受单个 `"*"` 的 `keychain-access-groups`；跨 App 读取全部钥匙串条目不是「加上 entitlement 就一定可用」，必须在 M0/M1 用真机做能力验证，并允许降级为「仅本 App / 已声明共享组」。
- **下一步**：合并 `env-probe` 分支（M0）→ M1 技术验证 → M2 只读浏览 → M3 写入与清理 → M4 安全与发布。

---

## 1. 项目现状分析

### 1.1 已有资产

| 模块 | 当前实现 | 评价 |
| --- | --- | --- |
| 工程骨架 | Xcode 工程，SwiftUI，App 部署目标 iOS 15.0，Bundle ID `com.xiaoliang.keyChainTools` | 可直接复用 |
| 界面 | `keyChainTools/UI/ContentView.swift`：模板 `Items` 列表，支持新增 / 删除 | **与产品无关，需要替换** |
| 数据层 | `ItemStore` + `Item`：JSON 持久化到 Application Support | 模板代码，Keychain 功能不需要，建议在 M0 清理 |
| RootHide 兼容 | `RoothideCompat.m`：运行时发现 jbroot、`dlopen` `libroothide`、支持 `roothide` / `roothide-path` / `dopamine-rootless` / `stub` 四种 backend | 已有较好基础 |
| 签名与 entitlements | `Scripts/ldid-sign.sh`，含 `platform-application`、`no-sandbox` 等 4 个 roothide 权限 | 缺少 `keychain-access-groups` |
| 打包发布 | `package-trollstore.sh`（TIPA）、`package-deb.sh`（Sileo，rootless / roothide / rootful） | 链路完整，但真机未实测 |
| 环境检测 | `env-probe` 分支：EnvironmentProbe / EnvironmentSelfCheck / EnvironmentView，8 项运行时自检（含 Keychain 读写删） | **未合并 main，建议作为 MVP 第一块功能** |
| 测试 | 单元测试 / UI 测试均为模板空用例 | 需要补齐 |
| 文档 | `Docs/Roothide-Xcode.md`、`TrollStore.md`、`Debian.md` | 偏构建发布，缺产品文档 |
| 工程卫生 | 测试 target 部署目标为 iOS 26.5（与 App 的 15.0 不一致）；Info.plist 残留 `remote-notification`；entitlements 残留 CloudKit / APNs；AppIcon 为空 | 需要一并清理 |

### 1.2 关键问题

1. **产品缺位**：工程名称是 keyChainTools，但用户打开 App 只能看到一个时间戳列表；没有任何钥匙串能力，也没有产品定义和验收标准。
2. **核心能力未验证**：Keychain 跨访问组读取受 `securityd` 权限模型限制，当前工程没有 `keychain-access-groups`，也没有能力探测界面。
3. **真机验证缺口**：现有三份文档均明确写了「未在真机 / 真越狱环境实测」，发布链路只是静态验证。
4. **模板遗留**：`Item` / `ItemStore` / `Items` 界面、CloudKit / 推送 entitlements、空 AppIcon 都会让后续开发背历史包袱。

### 1.3 本 PRD 的前提假设

> 以下假设来自工程名称、`env-probe` 分支中的 Keychain 自检，以及 TrollStore / Sileo 发布链路。若与实际目标不符，需要先调整本文档。

- 产品方向是 **Keychain 检查与管理**，不是通用越狱工具箱。
- 目标用户使用 **已越狱设备（RootHide / Dopamine rootless / rootful）** 或 **TrollStore 设备（未越狱）**。
- 支持范围以 **iOS 15.0 – 17.0** 为主（TrollStore 官方支持范围上限为 iOS 17.0）。
- v1.0 是 **单机、本地、离线** 工具，不做账号体系、云同步和联网功能。

---

## 2. 产品定义

### 2.1 一句话定义

> **keyChainTools 是一个运行在越狱 / TrollStore iOS 设备上的本地钥匙串检查与清理工具：按 App / 访问组浏览钥匙串条目，查看属性与密钥，并在明确授权和二次确认下进行增删改与残留清理。**

### 2.2 用户痛点

1. **系统没有钥匙串管理器**：iOS 不提供类似 macOS「钥匙串访问」的入口，普通用户看不到 App 写入了什么。
2. **卸载 App 后条目残留**：很多 App 把设备标识、登录 token 写入 Keychain，卸载后仍保留，造成「卸载重装仍自动登录」「换号注册仍判定同一设备」等问题。
3. **开发者调试 Access Group 困难**：验证 Keychain Sharing 是否生效，通常要写代码、看日志，缺少可视化工具。
4. **现有工具门槛高**：Keychain-Dumper 是命令行工具，需要越狱、签名、entitlements 配置；普通用户无法使用。
5. **环境差异复杂**：RootHide、Dopamine rootless、TrollStore、rootful 的路径和权限模型不同，出错后难以定位。

### 2.3 竞品与差异

| 产品 | 形态 | 优点 | 缺口 / 本产品差异 |
| --- | --- | --- | --- |
| KCleaner | TrollStore 应用 | 钥匙串清理、查看、导出导入，功能完整，中文用户认知度高 | 闭源；功能面较广（含 OTA、NVRAM 等）；本产品聚焦 Keychain 且强调可解释的诊断 |
| Keychain-Dumper | 越狱 CLI | 经典、直接、可脚本化 | 无 GUI；需要自己准备 entitlements；普通用户不可用 |
| Apps Manager | TrollStore / 越狱应用 | App 数据备份恢复，含 Keychain | 偏「备份恢复」，不是 Keychain 浏览器 |
| Xcode + Security API | 开发者工具 | 官方、可靠 | 只能调试自己的 App，无法看其他 App |

**差异化定位**：开源、可审计、中文优先、环境感知（RootHide / Dopamine / TrollStore / rootful）、默认只读、危险操作可回退。

### 2.4 产品原则

1. **本地优先，零联网**：不上传、不统计、不依赖服务端。
2. **默认只读**：进入「编辑模式」需要显式操作；删除必须二次确认。
3. **能力边界透明**：能看多少条目就显示多少，不把「仅本 App 可见」伪装成「全部钥匙串」。
4. **失败可解释**：所有 Keychain 错误显示可读原因和 OSStatus，不静默失败。
5. **安全优先于便利**：密钥默认打码、剪贴板自动过期、导出前强警告。

---

## 3. 目标与非目标

### 3.1 产品目标

| 编号 | 目标 | 说明 |
| --- | --- | --- |
| G1 | 10 秒内看清运行环境 | 启动后立即显示 backend、jbroot、Keychain 能力状态 |
| G2 | 3 步内找到目标条目 | 搜索 + 按类型 / 访问组 / App 筛选 |
| G3 | 安全完成一次清理 | 删除前可确认条目归属，默认只读，删除有二次确认 |
| G4 | 四个环境不崩溃 | RootHide / Dopamine rootless / TrollStore / stub 均能正常启动和降级 |
| G5 | 零秘密泄露 | 密钥不写入日志、不持久化、不在切后台后继续显示 |

### 3.2 成功指标（MVP 验收口径）

- 环境矩阵（RootHide、Dopamine rootless、TrollStore、普通 App / 模拟器）冷启动成功率 100%，无崩溃。
- 在可访问的访问组内，钥匙串列表加载 1,000 条目标 ≤ 2 秒；搜索响应 ≤ 200ms。
- Keychain 自检在已正确签名的设备构建上通过（写入 / 读回 / 删除一致）。
- 密钥默认打码；日志与诊断导出中不出现任何密钥明文（人工抽查 + 单元测试）。
- 3 名测试用户能在无指导下完成「找到某 App 的条目并删除一条」。
- 打包脚本仍能产出 `.tipa` 与 `.deb`，且 `verify-roothide-build.sh` 全部通过。

### 3.3 非目标

- 不做通用密码管理器：不做自动填充、浏览器扩展、密码同步、分享给他人。
- 不做 App Store 发行；不承诺未越狱、非 TrollStore 设备上的跨 App 读取。
- 不绕过 Secure Enclave / ACL：无法导出不可导出的私钥，无法绕过用户 Presence 验证。
- v1.0 不直接读写 `/var/Keychains/keychain-2.db`（数据库加密且强依赖系统密钥，风险高）。
- v1.0 不做跨组写入；写入仅限本 App 默认访问组（或显式声明的共享组）。
- 不做联网、账号、云备份、遥测。

---

## 4. 用户与场景

### 4.1 用户画像

| 角色 | 描述 | 核心诉求 |
| --- | --- | --- |
| 越狱开发者 | 正在开发使用 Keychain Sharing 的 App | 验证 access group 是否生效、模拟读写、排查 -34018 |
| 安全研究者 | 在自己设备上做合规审计 | 盘点条目、查看属性、导出元数据做对比 |
| 高级用户 / 洁癖用户 | 清理卸载 App 的残留、处理设备指纹 | 找到某个 App 的钥匙串并安全删除 |
| 排障用户 | 安装后无法使用钥匙串 | 看清环境、backend、签名与权限问题 |

### 4.2 用户故事

| 编号 | 用户故事 | 优先级 |
| --- | --- | --- |
| US-01 | 作为用户，我启动 App 后能知道当前是 RootHide / Dopamine / TrollStore / 普通环境，以及 Keychain 是否可访问 | P0 |
| US-02 | 作为用户，我能按类型浏览 Generic / Internet / Certificate / Key / Identity 条目 | P0 |
| US-03 | 作为用户，我能按 service、account、label 搜索条目 | P0 |
| US-04 | 作为用户，我能按访问组 / App 筛选条目 | P0 |
| US-05 | 作为用户，我能看到条目的完整属性和修改时间 | P0 |
| US-06 | 作为用户，我能在明确点击后查看某条密钥，并复制它 | P0 |
| US-07 | 作为用户，我能删除单条钥匙串并看到二次确认 | P0 |
| US-08 | 作为开发者，我能新增 / 编辑一条 Generic Password 用于测试 | P0 |
| US-09 | 作为用户，我能看到某个访问组属于哪个已安装 App，或标记为疑似残留 | P0（基础归属）/ P1（残留标签） |
| US-10 | 作为用户，我能一次清理某个 App / 访问组的全部条目（带预览与强确认） | P1 |
| US-11 | 作为用户，我能导出 / 导入钥匙串条目做迁移或备份 | P1 |
| US-12 | 作为用户，我能开启 App 锁，防止他人拿到手机后查看密钥 | P0 |

---

## 5. 版本范围

| 模块 | v1.0（MVP） | v1.1 | 后续（v1.2+） |
| --- | --- | --- | --- |
| 环境检测 | ✅ 完整 8 项自检 | 增加真机兼容性提示 | — |
| 钥匙串浏览 | ✅ 五类只读列表、搜索、筛选、详情 | 增加列排序自定义、批量选择 | 快照对比 |
| 密钥查看 | ✅ 打码 / 显示 / 复制 / 自动隐藏 | 十六进制 / Base64 切换 | 结构化解析（JSON / plist） |
| 单项删除 | ✅ 二次确认 + 结果反馈 | — | — |
| 新增 / 编辑 | ✅ 仅 Generic Password、仅本 App 组 | Internet Password 增改 | 自定义属性编辑器 |
| App 归属 | ✅ 基础 group→App 映射 | 残留 App 识别、排序 | App 图标缓存 |
| 批量清理 | ❌ | ✅ 按 App / 访问组预览 + 强确认 | 白名单 / 排除规则 |
| 导出 / 导入 | ❌ | ✅ JSON（元数据默认，密钥可选） | 加密备份包 |
| App 锁 | ✅ LocalAuthentication 可选 | — | — |
| 诊断 | ✅ OSStatus 解释、诊断导出 | 日志级别设置 | 远程排障（不联网，手动分享） |
| 界面语言 | ✅ 简体中文 | English | — |

---

## 6. 功能需求

> 优先级：**P0** = v1.0 必须；**P1** = v1.1；**P2** = 后续。

### 6.1 FR-ENV 环境检测（P0）

| 编号 | 需求 | 验收标准 |
| --- | --- | --- |
| FR-ENV-01 | 启动时展示当前环境卡片：RootHide / Dopamine Rootless / TrollStore / Rootful / 普通 App | 名称与 `EnvironmentProbe.activeKind` 一致；stub 环境显示「普通 App」 |
| FR-ENV-02 | 展示 `rh_compat_backend()` 返回值、jbroot 路径、是否找到 `libroothide.dylib` | 与 Console 中 `[RoothideCompat]` 日志一致 |
| FR-ENV-03 | 展示 Keychain 能力：本 App 组读写、可枚举访问组数量、是否声明通配符 | 与实际 `SecItemCopyMatching` 探测结果一致；能力未知时显示「未验证」 |
| FR-ENV-04 | 提供「运行自检」按钮，至少覆盖 backend、启动、`/var/jb`、jbroot、libroothide、Application Support、Keychain、uicache | 每项返回 PASS / FAIL / INFO；不适用环境返回 INFO，不崩溃 |
| FR-ENV-05 | 原始证据可展开：bundle path、iOS 版本、App 版本、entitlements 摘要 | 文本可复制；不含密钥 |
| FR-ENV-06 | 任何探测失败都只用告警卡片呈现，不阻塞进入钥匙串页 | 在模拟器 / stub 上完整走一遍无崩溃 |

**说明**：直接复用 `env-probe` 分支的 `EnvironmentProbe`、`EnvironmentSelfCheck`、`EnvironmentView`，合并前修正 Keychain 自检中的 `-34018` 提示文案。

### 6.2 FR-KC 钥匙串浏览（P0）

| 编号 | 需求 | 验收标准 |
| --- | --- | --- |
| FR-KC-01 | 支持五类条目：Generic Password、Internet Password、Certificate、Key、Identity | 每类独立请求；空类显示 0 条；不因某一类失败影响其他类 |
| FR-KC-02 | 列表展示：类型图标、主标题（service / server / label）、副标题（account / 摘要）、访问组短名、修改时间 | 无标题时按 `未命名 <类型>` 显示 |
| FR-KC-03 | 搜索：service、account、label、server、description；大小写不敏感；输入防抖 300ms | 输入即筛；清空恢复全部 |
| FR-KC-04 | 筛选：类型、访问组、App 归属；多个筛选条件可组合 | 筛选组合结果正确；有筛选条件时显示「已筛选 N 条」 |
| FR-KC-05 | 排序：修改时间倒序（默认）、创建时间、名称；排序偏好本地保存 | 重启后保留排序 |
| FR-KC-06 | 下拉刷新 + 工具栏刷新 | 刷新不丢失搜索条件；加载中不阻塞 UI |
| FR-KC-07 | 空态：按当前筛选条件给出不同文案与操作建议 | 例如「当前访问组没有 Generic Password 条目」 |
| FR-KC-08 | 错误态：显示 OSStatus、可读说明、重试按钮、诊断入口 | `-34018` 显示「缺少钥匙串权限」并链接到环境页 |
| FR-KC-09 | 顶部显示当前可见条目总数与访问组数量 | 数字与列表一致 |
| FR-KC-10 | 访问组 → App 归属：通过已安装 App 的 `Info.plist` 匹配 Bundle ID；匹配不到显示「未知 / 可能为残留」 | 匹配为尽力而为；无权限读取时降级显示访问组原文，不崩溃 |

**技术约束**：列表查询只请求属性（`kSecReturnAttributes` + `kSecReturnPersistentRef`），不请求 `kSecReturnData`，避免一次性解密全部密钥造成卡顿与内存膨胀。

### 6.3 FR-DETAIL 条目详情与密钥查看（P0）

| 编号 | 需求 | 验收标准 |
| --- | --- | --- |
| FR-DETAIL-01 | 详情页按类型展示属性表：service/account/label/description/comment/creator/type/access group/创建时间/修改时间/可访问性/同步标志 | 未知属性以原始 key 展示，可复制 |
| FR-DETAIL-02 | 密钥默认打码为 `••••••••`；点击「显示」后才加载并展示 | 进入详情页不会自动请求 `kSecReturnData` |
| FR-DETAIL-03 | 密钥显示 30 秒后自动隐藏；App 进入后台立即隐藏 | 用 `scenePhase` 验证；回到前台仍保持隐藏 |
| FR-DETAIL-04 | 「复制」写入剪贴板，60 秒后自动过期；复制后显示 toast 提示 | `UIPasteboard` expiration 生效；App 内提示「60 秒后自动清除」 |
| FR-DETAIL-05 | 二进制数据以十六进制预览（前 256 字节），支持复制完整 Base64 | 不因非 UTF-8 数据崩溃 |
| FR-DETAIL-06 | Certificate / Key / Identity 只展示元数据，不展示私钥内容 | MVP 不提供私钥导出 |
| FR-DETAIL-07 | 条目标题与列表均不包含密钥；日志、崩溃信息不包含密钥 | 代码审查 + 单元测试保证 |

### 6.4 FR-WRITE 新增 / 编辑 / 删除（P0）

| 编号 | 需求 | 验收标准 |
| --- | --- | --- |
| FR-WRITE-01 | App 默认只读；进入「编辑模式」需点击工具栏锁图标并确认；退到后台 30 秒后自动退出编辑模式 | 只读时隐藏新增 / 删除入口 |
| FR-WRITE-02 | 新增 Generic Password：service*、account*、password*、label、description、comment、accessibility（默认 WhenUnlocked） | 必填校验；保存成功后列表刷新并显示新条目 |
| FR-WRITE-03 | 编辑 Generic Password：可修改 service、account、password、label、description、comment；不修改未填写的密钥 | 保存后属性更新；取消不写入 |
| FR-WRITE-04 | 同一访问组内 `service + account` 重复时，提示「更新现有条目 / 取消」 | 不产生重复条目；错误 -25299 有可读提示 |
| FR-WRITE-05 | 删除单条：从列表左滑或详情页底部删除；必须二次确认；确认框显示条目名称与访问组 | 取消不删除；删除成功后列表与计数同步 |
| FR-WRITE-06 | v1.0 写入仅允许本 App 默认访问组；访问组字段只读展示 | 选择其他组时保存按钮禁用并提示「v1.0 暂不支持跨组写入」 |
| FR-WRITE-07 | 所有失败显示 OSStatus 与原因；成功后显示 toast 并提供撤销（仅新增/编辑，删除不可撤销） | 无静默失败 |

### 6.5 FR-APP App 归属与残留识别（P0 基础 / P1 增强）

| 编号 | 需求 | 验收标准 |
| --- | --- | --- |
| FR-APP-01 | 扫描 `/Applications` 与 `/var/containers/Bundle/Application` 下的 `Info.plist`，建立 Bundle ID → 显示名映射 | 无权限时跳过并显示「无法读取已安装 App 列表」 |
| FR-APP-02 | 访问组前缀 / 尾段能匹配 Bundle ID 时显示 App 名称与图标 | 匹配不唯一时显示括号后缀 |
| FR-APP-03 | 匹配不到任何已安装 App 的访问组标记「可能为残留」 | 仅作提示，不自动删除 |
| FR-APP-04 | 可切换「按 App 分组」视图，显示每个 App 的条目数（P1） | 分组列表可展开 |

### 6.6 FR-CLEAN 批量清理（P1）

| 编号 | 需求 | 验收标准 |
| --- | --- | --- |
| FR-CLEAN-01 | 按 App / 访问组发起批量清理，先展示「将删除 N 条」预览 | 预览列表只显示 service/account/类型，不显示密钥 |
| FR-CLEAN-02 | 必须输入确认词（如 App 名称）或二次 Face ID 才能执行 | 取消不执行任何删除 |
| FR-CLEAN-03 | 默认排除系统关键访问组（可配置白名单） | 白名单中的组不出现在批量选择中 |
| FR-CLEAN-04 | 清理完成后显示成功 / 失败数量与失败原因 | 部分失败不阻塞其余条目 |
| FR-CLEAN-05 | 清理前建议导出元数据备份 | 提供「先去导出」入口 |

> v1.0 不实现批量清理。原因：跨组删除权限不确定，且误删会影响其他 App 登录态。

### 6.7 FR-EXPORT 导出 / 导入（P1）

| 编号 | 需求 | 验收标准 |
| --- | --- | --- |
| FR-EXPORT-01 | 导出 JSON：格式版本、导出时间、设备信息、条目数组 | JSON 可被再次导入；字段稳定 |
| FR-EXPORT-02 | 默认只导出元数据；「包含密钥」需单独开关 + 强警告 + 本地认证 | 默认导出文件不含 `data` 字段 |
| FR-EXPORT-03 | 通过系统分享面板保存 / 发送；文件名含时间戳 | 文件可被 Files 保存 |
| FR-EXPORT-04 | 导入支持「合并（跳过重复）/ 覆盖同 service+account」两种策略 | 导入前展示预览与影响数量 |
| FR-EXPORT-05 | 导出文件写入时使用完整文件保护（`.completeFileProtection`） | 设备锁屏时文件不可读 |

### 6.8 FR-SEC 安全与隐私（P0）

| 编号 | 需求 | 验收标准 |
| --- | --- | --- |
| FR-SEC-01 | 可选 App 锁：使用 LocalAuthentication（Face ID / Touch ID / 设备密码） | 开启后冷启动与回前台需验证；验证失败不显示列表 |
| FR-SEC-02 | 密钥默认打码；显示后 30 秒自动隐藏；切后台立即隐藏 | 同 FR-DETAIL-03 |
| FR-SEC-03 | 剪贴板 60 秒自动过期；提供「立即清空剪贴板」按钮 | 验证 `UIPasteboard` 过期时间 |
| FR-SEC-04 | App 进入 App Switcher 时显示遮罩（blur / 空白），避免密钥出现在多任务截图 | 手动验证 |
| FR-SEC-05 | App 不包含任何网络请求代码；不申请网络相关 entitlement | 代码审查 + `otool -L` 不出现网络库 |
| FR-SEC-06 | 不采集分析数据、不上报崩溃、不写远程日志 | 无第三方 SDK |
| FR-SEC-07 | 密钥不写入磁盘、UserDefaults、日志；仅存在于内存与剪贴板（临时） | 搜索代码无 `UserDefaults` 存密钥路径 |
| FR-SEC-08 | 首次启动展示「仅用于本人设备 / 授权测试」免责声明 | 需点击确认后才能进入钥匙串页 |

### 6.9 FR-DIAG 诊断（P0）

| 编号 | 需求 | 验收标准 |
| --- | --- | --- |
| FR-DIAG-01 | 将常见 OSStatus 映射为中文说明：`-34018`、`-25300`、`-25299`、`-25308`、`-25293` | 每条错误都能显示「原因 + 建议」 |
| FR-DIAG-02 | 维护最近 100 条操作记录（时间、操作类型、结果、OSStatus），不记录密钥 | 可清空；App 重启后清空 |
| FR-DIAG-03 | 导出诊断报告：环境信息、权限摘要、错误记录、条目计数（不含密钥） | 通过分享面板导出文本文件 |
| FR-DIAG-04 | 诊断页提供「复制环境摘要」按钮 | 文本含 backend、jbroot、iOS 版本、App 版本 |

### 6.10 FR-SET 设置（P0）

| 编号 | 需求 | 验收标准 |
| --- | --- | --- |
| FR-SET-01 | 显示 App 版本、Build、iOS 版本、设备型号 | 与 Info.plist 一致 |
| FR-SET-02 | 安全设置：App 锁、剪贴板过期时间（30/60/120 秒）、密钥自动隐藏时间（15/30/60 秒） | 设置持久化 |
| FR-SET-03 | 文档入口：RootHide / TrollStore / Debian 说明（本地 Markdown 或 Safari 打开仓库链接） | 可点击跳转 |
| FR-SET-04 | 重置设置 / 清空诊断记录 / 清空剪贴板 | 操作有确认 |
| FR-SET-05 | 关于页：开源许可、免责声明、版本信息 | 无网络请求 |

---

## 7. 交互与信息架构

### 7.1 信息架构

```text
TabView
├── 钥匙串（默认）
│   ├── KeychainListView
│   │   ├── 搜索栏
│   │   ├── 类型筛选（Segmented / Menu）
│   │   ├── 访问组 / App 筛选
│   │   └── 条目列表
│   ├── ItemDetailView
│   │   ├── 属性区
│   │   ├── 密钥区（打码 / 显示 / 复制）
│   │   └── 删除入口
│   └── ItemEditorView（新增 / 编辑）
├── 环境
│   ├── 当前环境卡片
│   ├── 所有已知类型
│   ├── 原始证据
│   └── 运行时自检
└── 设置
    ├── 安全
    ├── 诊断
    ├── 文档
    └── 关于
```

### 7.2 关键流程

**流程 A：首次启动**

1. 展示免责声明 → 用户确认。
2. 自动进入环境检测，显示 backend、jbroot、Keychain 能力。
3. 若 Keychain 不可用：显示诊断建议（签名 / entitlement / 设备锁）。
4. 若可用：进入钥匙串列表，展示本 App 访问组内条目。

**流程 B：查找并查看密钥**

1. 进入「钥匙串」→ 选择类型 → 搜索 service / account。
2. 点击条目进入详情。
3. 点击「显示」→ 本地认证（若开启 App 锁）→ 显示密钥。
4. 点击「复制」→ 显示「已复制，60 秒后自动清除」。
5. 切后台或 30 秒后自动打码。

**流程 C：删除单条**

1. 左滑条目或进入详情 → 点击删除。
2. 弹出确认框：「确定删除 `<service> / <account>`？此操作不可撤销。」
3. 确认 → 调用 `SecItemDelete`。
4. 成功 → 列表移除并 toast；失败 → 显示 OSStatus 与原因。

**流程 D：新增测试条目（开发者）**

1. 点击锁图标 → 确认进入编辑模式。
2. 点击 + → 选择 Generic Password。
3. 填写 service / account / password（必填），可选 label / description。
4. 保存 → 若重复提示更新 / 取消 → 成功 toast。

### 7.3 空态与错误文案

| 场景 | 文案 |
| --- | --- |
| 无任何条目 | 「当前访问组还没有钥匙串条目。你可以点击 + 新建一条测试数据，或切换访问组查看。」 |
| 仅本 App 组可见 | 「当前签名只能访问本 App 的钥匙串组。要查看其他 App 的条目，需要设备构建具备跨组权限，可在「环境」页查看详情。」 |
| `-34018` | 「缺少钥匙串权限（-34018）。请确认构建已签入 `keychain-access-groups`，且 App 安装方式与签名匹配。」 |
| 设备未解锁 | 「设备已锁定，部分钥匙串条目暂时不可读。请解锁后重试。」 |
| 读不到已安装 App 列表 | 「无法读取已安装 App 列表，App 归属将只显示访问组名称。此功能需要无沙盒权限。」 |

### 7.4 设计约束

- 仅使用 iOS 15 可用的 SwiftUI API：`NavigationView`、`Form`、`List`、`.searchable`；不用 `NavigationStack`、`NavigationSplitView`、`@Observable`。
- 默认简体中文；后续通过 String Catalog 增加英文。
- 支持深色模式、动态字体、VoiceOver；图标按钮必须有 accessibility label。
- 不使用纯颜色表达状态：PASS / FAIL / INFO 同时有图标与文字。
- 最小点击区域 44pt。

---

## 8. 技术方案约束

### 8.1 分层架构

```text
SwiftUI Views
    ↕
ObservableObject Stores / ViewModels（@MainActor）
    ↕
KeychainService（协议，后台队列执行 Security API）
    ↕
Security.framework (SecItemAdd / CopyMatching / Update / Delete)

EnvironmentProbe ──► RoothideCompat（C / ObjC）
```

### 8.2 数据模型（建议）

```swift
enum KeychainItemClass: String, CaseIterable, Identifiable {
    case genericPassword, internetPassword, certificate, key, identity
}

struct KeychainItemSummary: Identifiable {
    let id: Data                 // kSecValuePersistentRef
    let itemClass: KeychainItemClass
    let title: String            // service / server / label
    let subtitle: String?        // account / summary
    let accessGroup: String
    let modifiedAt: Date?
    let appName: String?         // 由访问组映射
}

struct KeychainItemDetail {
    let summary: KeychainItemSummary
    let attributes: [(key: String, value: String)]
    let secret: Data?            // 仅详情页按需加载
}

struct KeychainFilter {
    var itemClass: KeychainItemClass?
    var accessGroup: String?
    var searchText: String
}
```

### 8.3 Keychain 查询策略

- **列表**：按 class 分别查询，`kSecReturnAttributes: true`、`kSecReturnPersistentRef: true`、`kSecMatchLimit: kSecMatchLimitAll`；不返回 `kSecReturnData`。
- **详情**：用 persistent ref 查询单条，按需 `kSecReturnData: true`。
- **删除**：用 persistent ref + class 查询并删除；删除前再次确认。
- **线程**：所有 `SecItem*` 调用放在专用串行后台队列，通过 `async/await` 包装；UI 只在主线程更新。
- **错误**：统一 `KeychainError` 枚举，保留 OSStatus 与操作名；用 `SecCopyErrorMessageString` 获取系统文案。
- **结果解析**：`SecItemCopyMatching` 可能返回 `CFArray` / `CFDictionary` / `CFData`，需按类型安全桥接，禁止强制转换。
- **能力探测**：不带 `kSecAttrAccessGroup` 查询一次，收集返回的 `kSecAttrAccessGroup` 集合；若包含本 App 组以外的组，则显示「可跨组浏览」；否则显示「仅本 App 组」。同时通过 `SecTask`（私有 API，仅用于诊断）读取自身 `keychain-access-groups` 声明做辅助说明。

### 8.4 Entitlements 策略

| 构建 | `keychain-access-groups` | 用途 | 风险 |
| --- | --- | --- | --- |
| Debug / Release（安全版） | `com.xiaoliang.keyChainTools` | 本 App 组读写、自检、开发调试 | 只能看到本 App 条目 |
| Release（全量能力实验版） | `*`（若系统接受） | 尝试跨组浏览 | iOS 13.5+ 可能被 `securityd` 拒绝；TrollStore / 越狱环境需实测 |
| 共享组版（可选） | 显式列出共享组 | 调试 Keychain Sharing | 需要知道具体组名 |

**关键决策**：v1.0 发布包默认使用「安全版」；「全量能力实验版」只作为技术验证 / 高级用户可选构建。UI 必须根据运行时能力显示范围，不得虚假宣传。

**跨组读取候选方案（按可行性排序）**：

1. `platform-application` + `keychain-access-groups = *`：仅当 `securityd` 把进程视为 platform binary 时有效（TrollStore / CoreTrust 或越狱 AMFI patch）。这是 M1 首要验证路径。
2. 显式组列表：打包 / 安装时扫描设备上已安装 App 的 entitlements（参考 Keychain-Dumper 的 `updateEntitlements.sh`），把组名写入签名。仅适合 deb / root 安装，TIPA 无法动态生成。
3. securityd hook / root helper：技术门槛与维护成本最高，列为 P2，不进入 MVP。

另外：

- 移除模板遗留的 `aps-environment`、`com.apple.developer.icloud-*` 与 `UIBackgroundModes remote-notification`。
- 在 `Scripts/ldid-sign.sh` / 验证脚本中增加 `keychain-access-groups` 存在性检查。
- 修正测试 target 的 `IPHONEOS_DEPLOYMENT_TARGET`（当前 26.5 → 15.0）。
- **ldid 注意**：ad-hoc 签名通常没有 Apple Team 前缀的 `application-identifier`；M1 必须验证 `keychain-access-groups` 的实际取值（建议使用带 Team ID 前缀的组名或确认默认组行为），否则即使签入组名也可能返回 `-34018`。

### 8.5 兼容性矩阵

| 能力 | RootHide | Dopamine rootless | Rootful | TrollStore（未越狱） | 模拟器 / 普通 App |
| --- | --- | --- | --- | --- | --- |
| App 启动 | ✅（主目标） | ✅ | ✅（尽力） | ✅ | ✅ |
| backend 检测 | `roothide` / `roothide-path` | `dopamine-rootless` | `stub` | `stub` | `stub` |
| 本 App 组 Keychain 读写 | ✅（需正确签名） | ✅ | ✅ | ✅（需正确签名） | ✅（需签名 / 模拟器） |
| 跨组 Keychain 浏览 | ⚠️ 待真机验证 | ⚠️ 待真机验证 | ⚠️ 待真机验证 | ⚠️ 待真机验证 | ❌ |
| TIPA 安装 | ❌ | ❌ | ❌ | ✅ | ❌ |
| deb / Sileo 安装 | ✅ | ✅ | ✅ | ❌ | ❌ |

### 8.6 性能预算

- 冷启动到环境卡片可见：≤ 1.5 秒（不含系统解锁）。
- 1,000 条条目首屏加载：≤ 2 秒；超过 1,000 条分页 / 增量加载（P1）。
- 搜索输入到结果刷新：≤ 200ms（本地过滤，防抖 300ms）。
- 详情页打开：≤ 300ms（不含密钥解密）；密钥加载单独显示 loading。
- 内存：列表不持有密钥 `Data`；详情关闭后释放。

### 8.7 测试策略

| 层级 | 范围 | 工具 |
| --- | --- | --- |
| 单元测试 | KeychainService（mock）、筛选 / 排序、OSStatus 映射、导出净化 | XCTest / Swift Testing |
| 集成测试 | 模拟器本 App 组：增 → 查 → 改 → 删；重复处理；错误分支 | XCTest |
| 设备测试 | RootHide、Dopamine rootless、TrollStore、rootful 手动矩阵 | 真机 checklist |
| 构建测试 | `verify-roothide-build.sh`、TIPA、deb 结构校验 | 脚本 |
| 安全测试 | 日志扫描、导出文件内容、剪贴板过期、后台遮罩 | 人工 + 单元测试 |

### 8.8 打包与发布

- 继续使用 `Scripts/package-trollstore.sh`、`Scripts/package-deb.sh`、`Scripts/verify-roothide-build.sh`。
- 版本号从 `MARKETING_VERSION 1.0`、`CURRENT_PROJECT_VERSION 1` 起；每次发布递增。
- 发布产物命名：`keyChainTools.tipa`、`keyChainTools_1.0_iphoneos-arm64.deb`、`keyChainTools_1.0_iphoneos-arm64e.deb`。
- 发布前必须更新 `Docs/*.md` 的「真机验证」状态，不能保留未验证却标记完成的描述。

---

## 9. 安全与隐私

### 9.1 威胁模型

| 威胁 | 影响 | 缓解 |
| --- | --- | --- |
| 设备丢失 / 他人拿到解锁手机 | 查看全部密钥 | 可选 App 锁；后台遮罩；剪贴板过期 |
| 恶意 tweak 读取 App 内存 | 获取密钥 | 无法完全防御；密钥只在详情页短期驻留；不常驻全局 |
| 导出文件泄露 | 批量密钥泄露 | 默认仅元数据；含密钥需二次确认；文件保护 |
| 剪贴板被其他 App 读取 | 单条密钥泄露 | 60 秒过期；提供立即清空 |
| 误删其他 App 登录态 | 用户数据损失 | 默认只读；单项删除二次确认；批量清理 P1 且有预览 |
| 伪造构建 / 恶意分发 | 用户安装后被窃取 | 文档说明只从官方渠道安装；开源可审计 |

### 9.2 数据处理原则

- 所有数据只在设备本地处理。
- 不持久化密钥；不写入 `UserDefaults`、文件、日志。
- 诊断信息脱敏：只记录条目计数与 OSStatus，不记录 service / account / 密钥。
- 导出文件由用户主动选择保存位置，App 不保留副本。

### 9.3 合规与使用边界

- App 内首次启动展示免责声明：仅限本人设备或已获得授权的测试设备。
- 不提供批量导出系统钥匙串的「一键窃取」能力；导出需逐项选择或显式全选 + 二次确认。
- 不接入网络，不做远程控制。

---

## 10. 里程碑

> 以 1 名开发者估算，单位为「人日」。日期按实际开始时间顺延。

| 阶段 | 内容 | 预估 | 退出标准 |
| --- | --- | --- | --- |
| M0 基础清理 | 合并 `env-probe`；删除 Items / ItemStore 模板；建立 TabView；建 KeychainService 协议与模型；清理 entitlements / 测试 target 部署版本；补 README / PRD 链接 | 1–2 天 | 工程可编译；环境页可用；模板代码清零 |
| M1 技术验证 | 真机验证 `keychain-access-groups` 能力（TrollStore / RootHide / Dopamine）；确定「安全版 / 实验版」构建策略；记录 OSStatus 与可见组数量 | 1–2 天 | 产出《Keychain 能力验证报告》；PRD 风险项有结论 |
| M2 只读浏览 | 五类列表、搜索、类型 / 组筛选、详情、密钥打码 / 显示 / 复制、空态 / 错误态 | 3–4 天 | 模拟器 + 至少 1 个真机环境完成 US-02 ~ US-06 |
| M3 写入与清理 | 只读 / 编辑模式、Generic Password 新增 / 编辑、单项删除、重复处理、App 归属基础映射 | 2–3 天 | US-07 / US-08 / US-09 通过；删除有二次确认 |
| M4 安全与发布 | App 锁、剪贴板过期、后台遮罩、诊断导出、AppIcon、TIPA / deb 构建、设备矩阵回归 | 2–3 天 | 成功指标全部满足；`ALL CHECKS PASSED`；发布说明完成 |

**MVP 总计约 9–14 人日。**

### Definition of Done（v1.0）

- [ ] 所有 P0 需求验收通过。
- [ ] `Items` 模板及 `Item` / `ItemStore` 完全移除。
- [ ] 环境矩阵至少覆盖 RootHide + 一个 TrollStore 设备；Dopamine 如无设备则记录为「未验证」。
- [ ] 密钥不出现在日志、诊断导出、崩溃信息中。
- [ ] `verify-roothide-build.sh` 通过；TIPA / deb 可生成并安装。
- [ ] README / PRD / 三份部署文档状态一致。
- [ ] 无 P0 级崩溃；主要流程 30 分钟 Monkey 测试无崩溃。

---

## 11. 风险与对策

| 风险 | 等级 | 影响 | 对策 |
| --- | --- | --- | --- |
| iOS 13.5+ 拒绝 `keychain-access-groups=*`，跨 App 读取不可用 | **高** | 产品核心价值受限 | M1 真机 spike；按环境实测能力展示；降级为「仅本 App / 已声明共享组」；如必须全量，另行评估越狱 helper / securityd hook（P2，不在 MVP） |
| TrollStore 对 fakesigned 应用的 Keychain 权限行为不确定 | 高 | 无法访问条目或 -34018 | 在 TrollStore 真机验证；提供安全版构建；UI 明确显示能力 |
| 误删其他 App 的钥匙串导致登录态丢失 | 高 | 用户数据损失 | 默认只读；单项二次确认；批量清理延后至 P1，且带预览 / 白名单 |
| 设备锁定时部分条目不可读 | 中 | 列表不完整 | 提示解锁；只显示可读条目；不重试到卡死 |
| 大量条目导致列表卡顿 | 中 | 体验差 | 列表不返回 data；分页 / 增量加载；后台队列 |
| SwiftUI iOS 15 能力限制 | 中 | 无法使用新 API | 统一使用 NavigationView / Form / List；CI 最低版本编译 |
| RootHide jbroot 发现失败 | 中 | 环境页显示错误 | 复用已有 backend 降级；环境页显示证据；不影响本 App 组 Keychain |
| 无真机 / 无越狱环境导致验证不足 | 高 | 发布后崩溃 | 模拟器 + 静态验证只能作为开发门槛；真机验证列为发布阻断项 |
| 用户将其用于非授权设备 | 中 | 法律 / 伦理风险 | 首次启动免责声明；本地无网络；文档声明使用边界 |

---

## 12. 待确认问题

1. **产品方向确认**：是否同意将 keyChainTools 定义为「Keychain 检查与清理工具」？如果目标是通用越狱工具箱，请调整范围。
2. **跨组能力优先级**：v1.0 是否必须支持浏览其他 App 的条目？如果 M1 验证不通过，是否接受「仅本 App / 已声明共享组」的 MVP？
3. **发布形态**：TrollStore（TIPA）与 Sileo（deb）哪个优先？是否需要同时维护？
4. **导出策略**：v1.0 是否只做元数据导出，密钥导出放到 v1.1？
5. **App 锁**：是否默认开启？是否接受「越狱环境下 App 锁只能提高门槛，不能作为安全边界」？
6. **中文名与图标**：显示名使用 `keyChainTools` 还是「钥匙串工具箱」？AppIcon 是否有设计稿？
7. **支持设备**：是否只做 iPhone，还是 iPad 也要完整适配？
8. **iOS 版本**：最低 iOS 15.0 是否保持？是否需要兼容 iOS 14（TrollStore 支持到 14.0 beta2）？

---

## 附录 A：Keychain 属性速查

### Generic Password

| 属性 | 常量 | 说明 |
| --- | --- | --- |
| service | `kSecAttrService` | 服务名，主要搜索键 |
| account | `kSecAttrAccount` | 账号 |
| label | `kSecAttrLabel` | 显示名称 |
| description | `kSecAttrDescription` | 描述 |
| comment | `kSecAttrComment` | 备注 |
| creator | `kSecAttrCreator` | 创建者代码 |
| type | `kSecAttrType` | 类型代码 |
| access group | `kSecAttrAccessGroup` | 访问组 |
| creation date | `kSecAttrCreationDate` | 创建时间 |
| modification date | `kSecAttrModificationDate` | 修改时间 |
| accessible | `kSecAttrAccessible` | 可访问性 |
| synchronizable | `kSecAttrSynchronizable` | 是否 iCloud 同步 |
| data | `kSecValueData` | 密钥数据 |

### Internet Password

| 属性 | 常量 |
| --- | --- |
| server | `kSecAttrServer` |
| account | `kSecAttrAccount` |
| protocol | `kSecAttrProtocol` |
| port | `kSecAttrPort` |
| path | `kSecAttrPath` |
| security domain | `kSecAttrSecurityDomain` |
| realm | `kSecAttrRealm` |
| authentication type | `kSecAttrAuthenticationType` |
| 其余通用属性 | 同 Generic Password |

### Certificate / Key / Identity

- 主要展示 `kSecAttrLabel`、`kSecAttrSubject`、`kSecAttrIssuer`、`kSecAttrSerialNumber`、`kSecAttrKeyClass`、`kSecAttrKeyType`、`kSecAttrKeySizeInBits` 等元数据。
- v1.0 不提供私钥导出与证书安装 / 删除。

---

## 附录 B：常见 OSStatus

| OSStatus | 常量 | 含义 | 建议 |
| --- | --- | --- | --- |
| `-34018` | `errSecMissingEntitlement` | 缺少钥匙串权限 | 检查 `keychain-access-groups` 是否签入最终二进制 |
| `-25300` | `errSecItemNotFound` | 未找到条目 | 刷新列表；确认访问组 |
| `-25299` | `errSecDuplicateItem` | 条目已存在 | 提示更新现有条目 |
| `-25308` | `errSecInteractionNotAllowed` | 设备锁定或需要交互 | 解锁设备后重试 |
| `-25293` | `errSecAuthFailed` | 认证失败 | 检查 ACL / 用户认证 |

---

## 附录 C：术语

| 术语 | 说明 |
| --- | --- |
| Access Group | 钥匙串访问组；同一组内的 App 可共享条目 |
| jbroot | RootHide 的随机越狱根目录，形如 `.jbroot-<16hex>` |
| RootHide | 一种隐藏越狱路径的越狱方案，使用随机 jbroot |
| Dopamine rootless | 无根越狱，越狱文件位于 `/var/jb` |
| TrollStore | 利用 CoreTrust 漏洞的永久签名安装器，不需要越狱 |
| TIPA | TrollStore 的安装包格式（IPA 的变体） |
| ldid | 在非 Apple 签名环境下写入 entitlements 的工具 |
| securityd | iOS 负责钥匙串访问控制的系统守护进程 |

---

## 变更记录

| 版本 | 日期 | 说明 |
| --- | --- | --- |
| v0.1 | 2026-12-21 | 初稿：基于现有工程与 `env-probe` 分支整理产品定位、MVP 范围、技术约束与风险 |
