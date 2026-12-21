# PRODUCT — keyChainTools（钥匙串工具箱）

> 开发用产品事实快照。以 `Docs/PRD.md`（v0.1，已批准）为唯一产品事实来源；本文件只抽取 UI 原型需要的事实，不引入新需求。

## 一句话

运行在越狱 / TrollStore iOS 设备上的**本地**钥匙串检查与清理工具：按访问组浏览钥匙串条目、看清运行环境、在默认只读的前提下安全清理。

## 用户

- 越狱 / TrollStore 高级用户：清卸载残留、处理设备指纹。
- 越狱开发者：验证 Keychain Sharing / access group 是否生效。
- 安全研究者 / 排障用户：盘点条目、看清环境与签名能力。

## 场景与任务（Operate）

用户拿手机打开 App，需要在 10 秒内：① 看清当前是 RootHide / Dopamine / TrollStore / 普通环境；② 快速按 service / account / 访问组找到某条钥匙串；③ 在明确确认后安全删除。全程本地、离线、零联网。

## 产品原则（决定 UI 取舍）

1. 本地优先、零联网。
2. **默认只读**；进入编辑模式需显式操作，删除必须二次确认。
3. 能力边界透明：能看多少就显示多少，不把「仅本 App」伪装成「全部」。
4. 失败可解释：显示可读原因 + OSStatus。
5. 安全优先于便利：密钥打码、剪贴板过期、后台遮罩。

## MVP 关键界面（本原型覆盖）

- **钥匙串**（默认 Tab）：可见条目数 / 访问组数、只读·编辑模式、搜索、类型筛选、访问组筛选、条目列表、空态。
- **环境**：当前环境卡片（backend / jbroot / iOS / App 版本 / 就绪状态）、Keychain 能力卡片、所有已知类型、原始证据（可展开）、8 项运行时自检（PASS / FAIL / INFO）。
- **设置**：安全、诊断、文档、关于、footer（本地运行，不联网）。

## 非目标

不做密码管理器、不联网、不绕过 Secure Enclave、v1.0 不做跨组写入 / 批量清理 / 导出。**本任务只交付 UI 原型，全部 mock 数据，不调用 Security.framework。**

## 约束

iOS 15.0 最低、SwiftUI、简体中文、支持深色模式与 Dynamic Type。仅用 iOS 15 可用 API（`NavigationView` / `TabView` / `Form` / `List` / `.searchable`）。
