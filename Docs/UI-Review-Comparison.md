# keyChainTools UI 工作树评审对比（A vs B）

> 评审日期：2026-12-21  
> 评审对象：
> - **工作树 A**：`/Users/xiaoliang/orca/workspaces/keyChainTools/ui-a-impeccable`，分支 `ui-a-impeccable`，commit `9d34aa1`
> - **工作树 B**：`/Users/xiaoliang/orca/workspaces/keyChainTools/ui-b-direct`，分支 `ui-b-direct`，commit `c31644f`
>
> 两边均完成：三个 Tab（钥匙串 / 环境 / 设置）SwiftUI 可运行原型、mock 数据、浅色 + 深色截图，`xcodebuild` 均 BUILD SUCCEEDED。

---

## 1. 结论

**推荐以工作树 A（/impeccable）为主方向继续迭代。**

A 的设计有更明确的产品气质：teal「验真」主色、临床仪表式的信息层级、统一的卡片 / 状态胶囊 / 等宽证据语言，整体更像一款专业安全工具，而不是系统设置页的延伸。A 还产出了 `PRODUCT.md`、`DESIGN.md` 和完整 `UI-REVIEW.md`，设计系统更容易继续维护。

B 的优势是更贴近原生 iOS 默认观感、结构保守稳妥，访问组数据更真实（直接展示 bundle ID），并单独拆出了编辑页。建议把 B 的「真实访问组数据展示」和「编辑页结构」吸收进 A，而不是直接选 B。

---

## 2. 分项对比

| 维度 | A（impeccable） | B（直接设计） | 评审倾向 |
| --- | --- | --- | --- |
| 视觉识别度 | teal 主色 + 临床仪表方向，三页统一，辨识度高 | 系统蓝 + 标准分组卡片，干净但较常见 | **A** |
| 信息层级 | 摘要 → 类型 chip → 访问组 → 列表，紧凑、扫描效率高 | 摘要卡片承载更多信息，分组感更强，但首屏略重 | **A 略优** |
| iOS HIG | 原生 Tab / Navigation / List / Form，结构规范 | 同样规范，几乎完全系统默认语言 | 平手 |
| 设计系统 | `Theme.swift` + `DESIGN.md` + `PRODUCT.md`，可复用 | `Theme.swift` 较薄，缺少设计系统文档 | **A** |
| 状态覆盖 | 只读/编辑、搜索、筛选、空态、PASS/FAIL/INFO、深色 | 同样覆盖，且单独做了 `ItemEditorView` | **B 略优（编辑页）** |
| 数据真实感 | 12 条 / 3 个访问组，列表显示「本 App / 腾讯组 / 阿里组」友好短名 | 12 条 / 9 个访问组，直接显示 `com.tencent.xin` 等 bundle ID，更像真实 dump | **B** |
| 深色模式 | teal 深色 tint 适配好，截图覆盖钥匙串 + 环境 | 蓝色系统适配稳，截图覆盖钥匙串 | **A 略优** |
| 可实施性 | 自定义 tint 与组件稍多，但仍使用 iOS 15 API | 更接近系统默认，落地成本更低 | **B 略优** |
| 截图质量 | 5 张（含两张深色），画面干净 | 4 张（含一张深色），画面干净 | 平手 |

---

## 3. 主要问题清单

### A（impeccable）

1. **类型 chip 横向裁切**：第 6 类「身份」只露出一部分，首屏看不到完整筛选项。B 也有同样的横向裁切，只是露出比例略小。建议改成两行自适应 chip 布局，或默认只展示「全部 / 密码 / 网络密码 / 证书」+「更多」菜单。
2. **访问组短名过于拟人化**：列表里的「腾讯组 / 阿里组 / 本 App」适合展示，但应同时保留完整 access group 的入口（详情页已有属性表，可加强）。
3. 模拟器为 iOS 26.5，Liquid Glass 外观不代表 iOS 15 真机视觉；需要在 iOS 15/16 真机或模拟器补一次截图。
4. 真实 Keychain 逻辑、App 锁、剪贴板过期仍为占位，符合本次任务范围，但下一阶段要接。

### B（直接设计）

1. **访问组数量与任务示例不一致**：B 使用 9 个访问组（更真实），但与任务里的「3 个」示例不同；如果产品决定采用「按 App 分组」逻辑，需要在 PRD 里统一。
2. **类型 chip 横向裁切**：与 A 相同，第 6 类需要横向滑动才能看到。
3. **缺少 `DESIGN.md`**：直接设计虽然完成度高，但后续换人维护时缺少 token / 方向说明。
4. 同样存在 iOS 26.5 模拟器渲染与 iOS 15/16 真机差异问题。

---

## 4. 页面对比

| 页面 | A 的亮点 | B 的亮点 | 备注 |
| --- | --- | --- | --- |
| 钥匙串 | 顶部摘要轻、类型 chip 清晰、teal 主色统一、行内 badge 精致 | 摘要卡片信息完整、访问组用 bundle ID 更真实、列表密度合适 | A 的 chip 裁切需修；B 的选中 artifact 需修 |
| 环境 | RootHide 卡片 + 能力卡 + 已知类型 + 证据 + 自检，层级最接近「诊断仪表」 | 信息布局稳，能力卡和已知类型列表清楚 | A 更像产品设计，B 更像系统设置 |
| 设置 | teal tint 贯穿 toggle / 菜单 / 图标，footer 可见 | 分组规范、danger zone 完整、编辑页拆分清楚 | A 视觉统一性更好，B 结构更工程化 |

---

## 5. 截图路径

### A

- `build/ui-review/01-keychain.png`
- `build/ui-review/02-environment.png`
- `build/ui-review/03-settings.png`
- `build/ui-review/01-keychain-dark.png`
- `build/ui-review/02-environment-dark.png`

目录：`/Users/xiaoliang/orca/workspaces/keyChainTools/ui-a-impeccable/build/ui-review/`

### B

- `build/ui-review/01-keychain.png`
- `build/ui-review/02-environment.png`
- `build/ui-review/03-settings.png`
- `build/ui-review/01-keychain-dark.png`

目录：`/Users/xiaoliang/orca/workspaces/keyChainTools/ui-b-direct/build/ui-review/`

---

## 6. 建议的下一步

1. **选定 A 作为视觉基线**，把 B 的真实 access group 展示方式 + `ItemEditorView` 结构合并进 A；同时吸收 B 环境页顶部「当前环境」卡片的淡绿色配色（绿色盾牌图标、浅绿底、绿色状态胶囊与小图标），但保留 A 的 teal 主体系。
2. 修掉 A 的类型 chip 裁切，补一张 iOS 15/16 真机或低版本模拟器截图。
3. 确认 B 的文本选中 artifact 是否为真实渲染问题（重跑一次截图即可判断）。
4. 以 A 的 `DESIGN.md` 为基础，补上 B 的编辑页规范，再进入真实数据层与 KeychainService 接入。
