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
- 类型图标色：密码=青(accent)、网络密码=蓝、证书=绿、密钥=橙、身份=紫（低饱和 tile 背衬 0.14 不透明度，保持克制）。

## 字体

系统 SF Pro / SF Compact，全部使用 Dynamic Type 文本样式（`largeTitle → caption2`），无硬编码字号。路径 / jbroot / access group / OSStatus 等「证据」用等宽（`.system(.monospaced)`）——仅用于代码与测量型数据，不作装饰。

## 间距与形状

- 间距阶：4 / 8 / 12 / 16 / 22 / 30。
- 卡片圆角 16（continuous），图标 tile 12，pill 用 Capsule。
- 更多空间给分组标题上方，紧凑给组内。卡片内行垂直 padding 12，命中区 ≥ 44pt。

## 组件语言

- 顶层：`TabView`（钥匙串 / 环境 / 设置）+ 每个 Tab 内 `NavigationView`，大标题。
- 钥匙串：`List`（inset grouped）＋ `.searchable` 抽屉 + 横向类型 chip 行 + 访问组 `Menu`。类型用 SF Symbol tile + 文字 badge。
- 环境：`ScrollView` + 卡片分组（`CardSection`），信息分层「一句话结论 → 能力 → 证据 → 自检」，不是调试日志堆叠。
- 设置：`Form` inset grouped，原生 Toggle / Picker(menu) / NavigationLink；危险动作用红色 destructive 文案按钮 + 确认。
- 状态徽标：Capsule + 图标 + 等宽英文 token（PASS/FAIL/INFO/WARN），行标题用中文。

## 交互与状态

默认只读；工具栏锁图标切换编辑（需确认），只读时 `+` 禁用。空态：不同筛选给出不同文案 + 恢复操作。所有图标按钮带 accessibility label。支持深色模式。

## 反参考（避免）

- 不用 `NavigationStack` / `NavigationSplitView` / `@Observable` / SwiftData。
- 不做卡片墙 / 大数字英雄区 / 渐变文字 / 玻璃拟态装饰 / 单侧色条。
- 不把状态做成纯颜色点；不只靠颜色区分类型。
