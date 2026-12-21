# DESIGN — keyChainTools UI

> 开发用设计系统契约（原生 iOS / SwiftUI，Operate 模式）。本文件记录可复用的视觉决策与 token，供实现和后续扩展对齐。

## 模式

**Operate**（用户完成任务：扫描—定位—清理）。Operate 的野心体现为精度与克制：结构、导航、交互严格遵循 HIG，品牌只通过 tint、字重、间距、状态色表达。拒绝「营销页 / 卡片墙 / 大数字英雄区」。

## 物理场景（决定明暗）

安全向的高级用户，夜里在昏暗房间解锁越狱 iPhone，检查 App 偷偷写了什么。界面应像一台**临床仪表**：冷静、精确、可读，而不是消费级 App 的热闹。→ 完整支持系统浅色 / 深色两套外观；不用纯黑当默认，也不强绑浅色；通过系统语义色自适应。

## 色彩策略：克制（Restrained）

- 中性底：`systemGroupedBackground`（页面）、`secondarySystemGroupedBackground`（卡片）、`separator`（分隔线）、`label/secondaryLabel/tertiaryLabel`（文字层级）。全部系统语义色 → 自动适配深色 / 提高对比度。
- **唯一交互 tint**：`AccentColor`「验真青」teal。
  - 浅色 `#0A7D70`（白底对比约 4.9:1，可承载白字填充按钮）
  - 深色 `#2FD9C4`（深底对比充足）
- 状态色独立于 tint，仅用于语义：PASS 绿、FAIL 红、INFO 蓝、WARN 橙。状态**永远图标 + 文字**，不靠纯颜色。
- **环境状态绿**：环境页顶部「当前环境」卡片采用极淡的绿色渐变 wash（`green.opacity(0.12)` → 卡片底）、绿色圆形底 + 绿色盾牌图标、绿色行小图标与绿「已就绪」胶囊，作为「环境就绪」语义；与交互 teal tint 并存、互不替代。
- 类型图标色：密码=青(accent)、网络密码=蓝、证书=绿、密钥=橙、身份=紫（低饱和 tile 背衬 0.14 不透明度，保持克制）。

## 字体

系统 SF Pro / SF Compact，全部使用 Dynamic Type 文本样式（`largeTitle → caption2`），无硬编码字号。路径 / jbroot / access group / OSStatus 等「证据」用等宽（`.system(.monospaced)`）——仅用于代码与测量型数据，不作装饰。

## 间距与形状

- 间距阶：4 / 8 / 12 / 16 / 22 / 30。
- 卡片圆角 16（continuous），图标 tile 12，pill 用 Capsule。
- 更多空间给分组标题上方，紧凑给组内。卡片内行垂直 padding 12，命中区 ≥ 44pt。

## 组件语言

- 顶层：`TabView`（钥匙串 / 环境 / 设置）+ 每个 Tab 内 `NavigationView`，大标题。
- 钥匙串：`List`（inset grouped）＋ `.searchable` 抽屉 + **两行类型 chip 网格**（全部 / 密码 / 网络密码 · 证书 / 密钥 / 身份，六项首屏完整可见，不再横向滚动隐藏第 6 项）+ 访问组 `Menu`。类型用 SF Symbol tile + 文字 badge。
- 列表行 meta 用**等宽真实 access group / bundle id**（如 `com.tencent.xin`）作为「证据」：`类型名 · bundle id · 修改时间`；详情页完整展示 team 前缀 access group 与 bundle id。组短名 pill 已替换为真实标识。
- 编辑页：独立 `KeychainItemEditorView`（新增 / 编辑 Generic Password 表单），从列表 `+` 与详情页「编辑条目」进入，teal 视觉语言不变。
- 环境：`ScrollView` + 卡片分组（`CardSection`），信息分层「一句话结论 → 能力 → 证据 → 自检」，不是调试日志堆叠。能力卡「可见访问组」数量与列表实际访问组数同源。
- 设置：`Form` inset grouped，原生 Toggle / Picker(menu) / NavigationLink；危险动作用红色 destructive 文案按钮 + 确认。
- 状态徽标：Capsule + 图标 + 等宽英文 token（PASS/FAIL/INFO/WARN），行标题用中文。

## 交互与状态

默认只读；工具栏锁图标切换编辑（需确认），只读时 `+` 禁用。空态：不同筛选给出不同文案 + 恢复操作。所有图标按钮带 accessibility label。支持深色模式（含设置页 footer 常驻于 tab bar 之上，不被遮挡）。

## 反参考（避免）

- 不用 `NavigationStack` / `NavigationSplitView` / `@Observable` / SwiftData。
- 不做卡片墙 / 大数字英雄区 / 渐变文字 / 玻璃拟态装饰 / 单侧色条。
- 不把状态做成纯颜色点；不只靠颜色区分类型。
