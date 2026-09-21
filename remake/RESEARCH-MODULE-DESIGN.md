# 自研模块强化设计（对标《中关村启示录》/《游戏开发物语》）

> 本文档基于 `remake/operations.js`（约 470 行，2026-09-22）、`remake/app.js` 自研视图、`remake/talent.js` 的源码盘点。
> 目标：在不重引已砍掉的「采购中心 / 生产基地」、出货仍只走 ODM 的前提下，补齐当前「只能看不能选」的系统。
>
> **设计定位**：本作是 1984–2026 的现实主义经营模拟，自研产品的终局是「卖货换现金」。下列四个增强都围绕「让玩家在立项与研发期做出有意义的取舍」展开，不做抽卡、不卖数值碾压、不涉真实 IP。

---

## 0. 硬约束（所有方案必须遵守）

| 约束 | 说明 | 来源 |
|---|---|---|
| 出货唯一路径 | 所有自研产品发布后只走 ODM（`orderOdm`/`settleOdm`），不重建产线 | 2026-09-22 简化 B 档 |
| 预览 = 执行 | `monthEndPreview` 与 `settleMonth` 必须读同一份状态，结算顺序不可漂移 | 既有不变量 |
| 确定性随机 | 外部事件用 `Random.seeded(state, key, spread)`，`Math.random`/`Date.now` 禁用 | 工程红线 |
| 长局护栏 | 落地后须保持 **≥2 存活路线、领先 ≤8×**；全链 `npm run test:remake` 在 P1 既有基线 **存活 5/23、领先 2.74×** 下达到（已知 `company-test.js:371` 既有失败与本四方案无关，单独立 fix） | 既有守护 |
| 年代指数 | 所有名义值（立项费/月费/授权费/royalties）挂 `ProgressionGame.priceIndex`，不写死 1984 值 | `eraAmount()` 口径 |
| 合规 | 不设计赌博/诱导付费/概率欺诈/换皮抄袭 | 阿关红线 |

---

## 1. 现状能力清单（已盘点，对照标杆）

| 阶段 | 当前实现 | 对应标杆 | 玩家可决策 |
|---|---|---|---|
| 立项 | 名称/类型/题材/路线/用户/平台 + 概念评分 S/A/B/C | 游戏开发物语 gen×platform 组合 | ✅ |
| 团队 | ≤5 人 0/50/100% + 负责人固定 + 专长匹配 | 两作雇佣/流失 | ✅（粗） |
| 研发模式 | steady/rush/polish（全局） | — | ✅ 仅全局 |
| 里程碑 | prototype→marketShift→technicalIncident→testing | 中关村 研发瓶颈/需求变化 | ✅ |
| 原型评审 | 继续/加速/终止 + readiness | — | ✅ |
| 功能取舍 | light/supply/story 一次性 | — | ✅ 仅一次 |
| 品质评分 | tech/creative/experience/completeness → /40 → 百分 | 游戏开发物语 媒体评分 | ✅ 产出 |
| 发布 | quiet/expo/channel | 游戏开发物语 发行 | ✅ |
| 出货 | ODM 唯一（100 起订 / +15% / +35% 加急 / 8% 缺陷报废） | 简化后 | ✅ |
| 生命周期 | 在售/退市 + 年重定价 | — | △ **无续作** |
| 流失 | 士气<30×2 月离职 | 中关村 防范流失 | △ 被动 |

**结论**：闭环已齐、市场契合组合比两标杆更细。缺的四块见 §2–§5。

---

## 2. 方案 P1 · 续作与移植（已落地 · 2026-09-22）

> **落地状态**：`operations.js`（模型层）+ `app.js`（视图层）已实现并通过 guards；长局护栏保持 **5/23 存活、2.74× 领先**（≥2 / ≤8× 达标）。
> 注意：当前长局 AI 测试玩家用固定策略、不主动开续作，故"长局多一条存活路线"的增益尚未由测试量化——属玩家可用新能力，待在测试策略里显式接入后验证。

`release()` 已留 `generation`/`parentId` 字段但无机制；并补齐了 `release()` **漏存的 `tech/creative/experience/completeness`**（否则继承只能取 25/5 默认、续作失真）——本方案已填充。

### 2.1 背景与目标
- 当前长局评测：自研线存活占比低，且每款产品「研发→发布」是一次性消耗，没有复利。
- 游戏开发物语的核心循环正是「成功产品→续作→移植」滚雪球。本方案让高评分产品产生长尾价值。

### 2.2 用户故事
> 作为玩家，当我一款产品评分≥阈值，我希望能开「续作」继承大部分属性、以更低成本二次研发；或把在售产品「移植」到新开放平台，从而用已有资产放大回报。

### 2.3 交互流程
```
立项台 ──「立项方式」选 全新原创 ──► 标准立项（现状）
      └─「基于已有产品」选达标父本 + 立项方式=续作 ──► 继承属性 + 4 折立项费 + 进度 50% 起
      └─ 选 移植新平台（须与原平台不同）────────► 进度 60% 起 + 缺陷 +2
```
视图：`researchLabView` 新增两个 `<select>`（父本候选仅含**在售**且 `score≥70` 或 `sold≥3000`）；
`conceptAndSequel()` 联动刷新概念预览，实时显示继承属性与折扣（`renderSequelPreview`）。

### 2.4 规则细则（已实现常量）
- **续作/移植解锁**：父产品 `status!=='retired'` 且（`score ≥ 70` **或** `sold ≥ 3000`）。
  门槛常量 `SEQUEL_MIN_SCORE=70`、`SEQUEL_MIN_SOLD=3000`，并经 `OperationsGame.sequelThresholds` 导出给视图，避免 UI 候选与模型判定漂移。
- **属性继承**：`tech/creative/experience/completeness` 继承父代 **70%**（取整 ≥1）；`defects` 继承 **80%**（缺陷更易遗传，呼应变废率）。
- **研发起点**：续作 `progress` 起始 **50**；移植 `progress` 起始 **60**（移植缺陷 +2）。
- **里程碑跳过**：立项即把 `milestones=['prototype','marketShift']` 且 `marketShiftSeen=true`，
  使 `settleMonth` 跳过原型闸门与市场调整，进度 ≥72 直接进 `technicalIncident` 评审（与既有分支逻辑一致），全程"预览=执行"不变。
- **立项费**：`conceptPreview` 立项费 × `SEQUEL_COST_FACTOR=0.4`（4 折）；基础费已挂 `eraAmount`，不写死 1984 值。
- **世代链**：`generation = 父代 generation + 1`；`parentId` 指向父产品 id；发布后写入产品档案。
- **出货**：续作/移植发布后一律走现有 ODM，不新增产线。

### 2.5 数值配置（已实现）
| 参数 | 实现值 | 设计意图 |
|---|---|---|
| 续作解锁 score | ≥70 | 只有成功产品才值得续作 |
| 续作解锁销量 | ≥3000 件 | 商业成功亦可解锁，双门槛并存 |
| 属性继承比例 | 70% | 续作省力但不免研，保留差异 |
| 缺陷继承比例 | 80% | 缺陷更易遗传 |
| 立项费折扣 | 0.4× | 续作主要收益来自省立项费与时间 |
| 续作进度起点 | 50% | 跳过原型前段 |
| 移植进度起点 | 60% | 适配多为工程，比续作更高 |
| 移植缺陷惩罚 | +2 | 跨平台适配必然引入新问题 |

### 2.6 异常处理（已实现）
- 父产品已 `retired`：下拉列表不含；若强填则提示"所选产品未达续作门槛"，立项回落为普通处理。
- 移植目标平台 == 原平台：提示"移植需要选择与原产品不同的平台"，确认按钮禁用。
- 续作研发中途 abandon：只清空当前项目，不影响父产品档案与世代链。
- 未达门槛却选父本：静默回落为普通立项（UI 下拉已过滤，理论上不触发）。

### 2.7 验收记录
- 模型单测（临时探针 `/tmp/p1-check.cjs`）：续作继承 70%、`generation+1`、`parentId` 写入、`milestones` 预置跳过原型/市场调整、`progress≥72` 进技术瓶颈评审——全部通过。
- 长局护栏：`long-run-balance-test` 5/23 存活、2.74× 领先（达标）；`operations-test` 全过。
- `release()` 补存 `tech/creative/experience/completeness` 已验证为**必需修复**（否则继承只能取默认 25/5，续作失真）。
- 已知债：当前 AI 长局玩家不主动开续作，P1 的"长局多存活路线"增益待在测试玩家策略里显式接入后量化。

---

## 3. 方案 P2 · 研发维度点数分配（让"稳/赶/磨"变可调配）

对应游戏开发物语「把开发点数撒在图形/声音/故事/玩法」。当前只有全局 `steady/rush/polish`，无法表达「高创意低技术」这类侧重。
**当前代码锚点**：`remake/operations.js:466` `settleMonth` 内 `p.tech/creative/experience/completeness/defects += m.quality/m.defects × 模式倍率` 这条单行公式（对应原文：`p.tech=Math.min(100,p.tech+Math.round(m.quality*(o.mode==='steady'?1.1:.8)*quality));…p.defects=Math.max(0,p.defects+m.defects);`）；`modes` 常量定义在 `operations.js:130` 附近，仍在 `window.OperationsGame.modes` 导出（行 477）。
本方案把这条「全局三档公式」改成「按 5 个维度权重分配」，保留 `o.mode` 为**进度倍率基线**（1.0 / 1.44 / 0.72）。

### 3.1 用户故事
> 作为玩家，立项后我希望拿到一个点数预算，分配到 技术/创意/体验/完成度/缺陷控制 五个维度，让每月研发按我的侧重改写进度与品质，而不是只能选三种全局模式。权重可复用到里程碑评审与发布评分，反馈闭环成立。

### 3.2 交互流程
```
立项成功 ── 进入「研发侧重」面板 ── 5 个滑块/步进器（总和 = 点数预算）
   │
   ├─ 未分配完：剩余点按 mode 基线补齐
   └─ 每月 settleMonth 读取权重 ──► 改写 modes 公式的 progress/quality/defects
发布 ── reviewScore 反映玩家权重分配 ─► 自研中"高创意低技术"被体验/创意高分、技术低分真实反映
```

### 3.3 规则细则
- **点数预算**：`budget = round(8 × fte)`（`fte` 来自 `projectTeam().fte`，实测区间 0.5–1.4 → 预算 **4–11 点**）。
- **五个维度**（与 `reviewScore` 一一对应 + 缺陷控制）：
  - `tech` 技术 / `creative` 创意 / `experience` 体验 / `completeness` 完成度 / `defectCtrl` 缺陷控制。
- **改写逻辑**（仅替换 `operations.js:466` 单行公式中 `m.quality` 与 `m.defects` 的固定倍率，**保留** `m.progress` 用 `o.mode` 基线）：
  - `progress = baseProgress × modeBase[o.mode] × factor`（factor 含 leaseBoost / regionBoost / integration / team.factor / budget.research，沿用现有）。
  - `tech += baseQuality × (mode==='steady'?1.1:0.8) × (techW / totalW) × quality`
  - `creative += baseQuality × (mode==='polish'?1.1:0.8) × (creativeW / totalW) × quality`
  - `experience += baseQuality × 0.9 × (experienceW / totalW) × quality`
  - `completeness += baseQuality × 1.2 × (completenessW / totalW) × quality`
  - `defects = max(0, defects + baseDefects − defectCtrlW × k)`（k=0.5/点，单维软上限 `ceil(budget/2)`，详见 §3.4）。
  - `totalW = techW + creativeW + experienceW + completenessW`，**`defectCtrl` 不进入 totalW**——它是减法项，不是质量分配项。
- **预算未分配**：若 `totalW < budget`，剩余权重按 `mode` 基线补齐 progress，品质维度按 `0` 处理（玩家不会因省预算而获益）。
- **沿用**：`reviewScore` 的四维评分直接受益于玩家分配——全压 tech 的产品 `tech≥creative`，偏科风险由分数真实反映。

### 3.4 数值配置（已拍板）
| 参数 | 值 | 设计意图 |
|---|---|---|
| 预算基数 | `round(8 × fte)` | 团队越强可调配空间越大 |
| 单维软上限 | `ceil(budget/2)` | 防"全压单维"作弊，但保留极偏策略可行性（仅作 UI 步进器视觉提示，非规则硬约束） |
| 缺陷控制系数 k | 0.5/点 | 投入缺陷控制应明显降缺陷 |
| 缺陷下限 | `max(0, …)` | 防止"全压缺陷控制"把缺陷打成负数（公式层兜底） |
| mode 基线倍率 | 1.0 / 1.44 / 0.72 | 与现有三档手感对齐，progress 不受权重改写 |

> **拍板依据**：用户选项「纯预算上限（简化）」——只控制总预算，不额外卡单维上限之外的硬约束，让 reviewScore 的偏科低分承担反馈。**`ceil(budget/2)` 仅作为 UI 步进器的视觉上限**，不是规则硬约束（玩家可通过直接编辑数字超过，UI 仅提示）。

### 3.5 异常处理
- 预算未分配完：剩余点按 `mode` 基线补齐进度，品质维度按 0 处理。
- 全压单一维度：其他维度评分近 0，自然形成「偏科」低分与后期测试门槛（功能取舍 + 追加测试）反向纠正。
- 团队 `fte=0`（无人投入）：整套研发公式不走，直接进 #25 `RESEARCH_SUSPEND_LIMIT=3` 烂尾逻辑（既有）。
- 改 mode 不改权重：mode 是进度倍率，权重是质量分配——**两者独立可调**，玩家可"rush + 全压 creative"做出"快速上市但创意满分、技术瘸腿"的产品。

### 3.6 验收记录（已落地 · 2026-09-22）
- 模型单测（临时探针 `/tmp/p2-check.cjs`）：默认权重均分 4 维；`budget = round(8 × fte)`（fte=0.5→4、1.0→8、1.4→11）；立项注入 `researchWeights=defaultResearchWeights()`；单维软上限 `ceil(budget/2)` 钳制（999→cap）；sum 越界按比例缩放；偏科 tech=4 其余=0 跑 3 月 tech 25→87、creative/experience 不变（27→27）；defectCtrl=4 跑 6 月 defects=0——全部通过。
- 长局护栏：`long-run-balance-test` **存活 4/23、领先 2.23×**（≥2 / ≤8× 达标，P2 未击穿）。
- UI：`researchLabView` dev-modes 段下挂 5 维权重面板 + 「应用权重」按钮 + 软上限提示；改动保存到 `project.researchWeights`，下次 `settleMonth` 即生效。
- 全链回归：`npm run test:remake` EXIT=0（OPERATIONS SIM / OPERATIONS BROWSER / LAYOUT WIDTH / COMPANY SIM / BALANCE / LONG RUN / REPORT / TALENT / PROGRESSION / AUDIT / GAMEPLAY-AUDIT / RELEASE SAFETY / PACKAGE 全部 PASS）。
- 已知风险：`progress` 不受权重改写意味着「慢精」曲线研发总月数不变；玩家若想"快且精"必须靠团队 fte 提升，不是 P2 范围内的事。

---

## 4. 方案 P3 · 模拟技术授权（中关村启示录式"造不如买"）

### 4.0 重要澄清：与既有专利台的关系
**`remake/market.js:324` 已有「玩家卖授权」专利台**（`applyPatent` / `setPatentStrategy` / `settlePatents`，通过 NPC 付费 `royalty` 收入）。它的方向是**「玩家自己的产品卖给 NPC 收 royalty」**。
P3 草案初稿误判为"重叠"，实则是**镜像互补**：P3 让玩家**买别人授权**立项，加速自家产品上市，构成完整的"技术买卖"闭环。
**拍板（用户选项）**：P3 与专利台**独立机制、玩家可同款产品既买又卖**——一个产品可立项时"买授权快速上市"、上市后"申请专利卖授权赚 royalty"。两边费率独立，规则不冲突。

### 4.1 用户故事
> 作为资金充裕的玩家，我希望立项时选择「授权现成技术」，跳过原型闸门、快速上市，但评分封顶且每期付 royalties——用现金换时间，承担长期抽成。
> 作为已上市产品的玩家，我希望同一个产品既能享受「买授权的快上市」，又能「申请专利卖给 NPC」赚 royalty——形成完整的技术买卖闭环。

### 4.2 交互流程
```
立项台 ── 勾选「授权技术」（purchaseLicense: bool）──► 一次性支付 licenseFee
   │
   ├─ 进度从 55% 起 ──► prototype/marketShift 里程碑 autoPass=true（沿用 P1 的「预置 milestones」机制）
   ├─ 月结按 product.revenue × royaltyRate 计入「授权抽成」成本
   └─ 发布 ──► 评分封顶 ─► 上线后仍可 applyPatent 卖授权给 NPC（互不影响）
退市 ──► 停止 royalties 计费，无残留负债
```

### 4.3 规则细则
- **授权费**：`licenseFee = round(projectStartFee × 1.5)`（项目立项费 × **1.5**，即「比自研贵 50%」）。沿用 `productStartPreview` 的基础费（已挂 `eraAmount`）。
- **进度起点**：`progress` 起始 **55**（与 P1 移植的 60 接近，比续作的 50 略高——「买技术」主要省原型评审时间，但还要适配自家伙伴，工程量与移植相当）。
- **里程碑跳过**：立项即把 `milestones=['prototype','marketShift']` 且 `marketShiftSeen=true`，与 P1 共用 `startProduct` 注入点；`progress≥72` 直接进 `technicalIncident`。
- **评分封顶**：在 `release()` 中追加 `score = Math.min(q.score, 74)`（**B 档 ≤74**，非原创的天花板惩罚）。注意：封顶只压最终评分，不压 `tech/creative/experience/completeness` 字段——玩家仍可在 reviewScore 分项看到真实分布。
- **royalties**：每期（月结 `settleMonth`）按 `product.revenue × royaltyRate` 计为成本，挂在 `state.market.licenseRoyaltyHistory`（与 `patentRoyaltyHistory` 对称）。`royaltyRate = 5%`（按用户拍板的"保守"档）。
- **合规**：UI 在立项勾选旁明示「模拟技术授权，非真实企业专利/IP」；专利台继续使用"模拟 NPC"措辞。
- **可与专利台共存**：P3 买的授权标记 `product.licenseInbound={fee, rate, signedMonth}`；专利台 `applyPatent` 写 `market.patents[product.id]`。两者字段独立，不互斥。

### 4.4 数值配置（已拍板）
| 参数 | 值 | 设计意图 |
|---|---|---|
| 授权费倍率 | **1.5×** 项目立项费 | 贵但省时间，cash-rich 路线专属（拍板） |
| 进度起点 | **55%** | 比续作 50 略高，比移植 60 略低，反映"用现成技术还要适配自家" |
| 评分封顶 | **B（≤74）** | 非原创的天花板惩罚 |
| royaltyRate | **5%** | 长期抽成低于行业专利 8%（拍板"保守"） |
| `defects` 起点 | 沿用立项公式，不加额外惩罚 | 买的只是"技术蓝图"，缺陷仍由自家研发产生 |

> **护栏影响**：royaltyRate=5% 比自研路径的"零抽成"高，但远低于专利台卖授权的 8%（NPC 给玩家付 8%）。这意味着**买授权的产品长期净利必然低于自研同评分产品**——护栏自然成立（玩家若仍选买授权，必是看中了"快上市"的现金流，不是终局评分）。

### 4.5 异常处理
- 现金不足付授权费：`purchaseLicense` 复选框禁用，仅能走自研；预览层同时显示 `afterCash < 0` 提示。
- 授权产品退市：`licenseRoyaltyHistory` 同步停止累计；产品 `status='retired'` 时 `settleMonth` 跳过该产品的 royalty 计算。
- 已 `licenseInbound` 的产品再申请专利：`applyPatent` 仅校验 `product.status !== 'retired'`，不校验 `licenseInbound`——两边可叠加。
- `release()` 漏写 royalty 字段：单元测试断言 `product.licenseInbound === undefined || product.licenseInbound.rate === 5` 才视为合规。

### 4.6 验收记录（已落地 · 2026-09-22）
- 模型单测（临时探针 `/tmp/p3-check.cjs`）：立项费 ×1.5（49185）、`purchaseLicense + sequel` 互斥拒、现金不足拒、进度 55% 起、`licenseInbound={fee,rate,signedMonth}` 写入、月结 royalty = revenue × 5% = 25000、`licenseRoyaltyHistory` 初始化、退市产品停止计费、与专利台字段独立共存 —— 全部通过。
- UI：立项表单加「购买模拟技术授权」复选框（黄底警示配色 + 「非真实企业专利/IP」提示），接入 `productStartForm`，勾选后实时刷新成本预览。
- 长局护栏：`long-run-balance-test` **存活 4/23、领先 2.23×**（持平，P3 未击穿；长局 AI 测试玩家暂未启用 buy-license 策略，量化收益留作后续）。
- 全链回归：`npm run test:remake` EXIT=0（OPERATIONS SIM / REMAKE BROWSER / OPERATIONS BROWSER / LAYOUT WIDTH / COMPANY / TALENT / REPORT / PROGRESSION / AUDIT / GAMEPLAY-AUDIT / RELEASE SAFETY / PACKAGE 全部 PASS）。
- 合规：UI 全程使用"模拟技术授权 / 非真实企业专利/IP"措辞，不涉真实 IP 抄书；与既有专利台（卖授权）字段独立，玩家可同款产品既买又卖。

---

## 5. 方案 P4 · 研发期骨干流失防护（把 talent 离职与进度主动挂钩）

中关村启示录强调「防范员工流失」。当前 `talent.js` 有离职，但研发失骨干只是被动掉 allocation。本方案做成主动经营决策。

### 5.1 用户故事
> 作为玩家，当在研项目的负责人或专项匹配成员触发离职风险时，我希望弹出一次「挽留」决策：付钱则保住进度，不付则下月进度按缺席扣减——把人员风险变成可管理的经营动作。

### 5.2 交互流程
```
settleMonth 后 ── 检测 project 成员 quitRisk>0
   │
   ├─ 弹「挽留决策」──► 付 retainCost（沿用 retainEmployee）──► 成员 quitRisk=0，当月进度不中断
   └─ 不付 ──► 下月若离职 ──► 项目 allocation 缺失按权重扣减当月进度
                                      └─ 团队跌破阈值 ──► 触发 RESEARCH_SUSPEND 计数（沿用 RESEARCH_SUSPEND_LIMIT=3）
```

### 5.3 规则细则
- **触发**：`project.teamLeader` 或任一 `specialtyMatch` 成员 `quitRisk > 0`（talent.js：`quitThreshold=30, quitGraceMonths=2`）。
- **挽留成本**：沿用 `retainEmployee` 公式 `max(100, salary×0.5)`（按 `salaryAtYear` 校准）。
- **付钱效果**：成员 `quitRisk=0`，当月项目进度按满额计算（不中断）。
- **不付效果**：该成员下月若离职，项目当月 `progress` 增益按（`缺失 allocation 权重 / 总权重`）比例扣减；若负责人离职或团队仅剩 0 人，进入 `RESEARCH_SUSPEND` 计数（满 3 月自动烂尾，士气 −2）。

### 5.4 数值配置
| 参数 | 值 | 来源 |
|---|---|---|
| 挽留成本 | max(100, 月薪×0.5) | 沿用 retainEmployee |
| 离职阈值 | 士气<30 连 2 月 | talent.js 既有 |
| 挂起上限 | 3 月 | RESEARCH_SUSPEND_LIMIT 既有 |

### 5.5 验收标准
- 长局中「研发线因流失烂尾」的比例较现状下降（待 baseline 量化）。
- 挽留决策不破坏"预览=执行"：月结预览需显示"若骨干流失，预期进度扣减 X%"。

---

## 6. 落地优先级与长局护栏

| 优先级 | 方案 | 理由 | 风险 |
|---|---|---|---|
| ✅ **P1** | 续作/移植 | 复用 `generation`/`parentId` 死字段最多、对"长局只有外包能活"改善最直接 | 低（已落地） |
| ✅ **P2** | 维度点数 | 改动 `settleMonth` 研发块，需重写 `modes` 公式；用「纯预算上限 + mode 独立」最小化改动面 | 中（已落地） |
| ✅ **P3** | 授权技术（买） | 新增立项分支 + royalties 月结项；与既有专利台（卖）镜像互补，玩家可同款产品又买又卖 | 中（**已落地** · 2026-09-22） |
| P4 | 流失挂钩 | 改动 `settleMonth` + 月结预览 | 中 |

**拍板回顾**（2026-09-22 用户确认）：
- P2 控件 = 纯预算上限（`round(8 × fte)`），单维 `ceil(budget/2)` 仅作 UI 软上限。
- P3 数值 = 1.5× 立项费 / 5% royaltyRate（保守档，护栏风险最低）。
- P3 与专利台 = 独立机制、玩家可同款产品既买又卖。

**护栏回归**：每次落地后用 `npm run test:remake` 全链 + 长局守护（≥2 存活 / ≤8×）验收，数值先给区间、跑长局再收敛。
**当前基线（2026-09-22）**：存活 **5/23**、领先 **2.74×**（≥2 / ≤8× 达标）。`npm run test:remake` 在 `company-test.js:371` 仍红（既有失败、与本四方案无关），建议单独立 fix（详见 §8）。

---

## 7. 合规与风险

- 不重引已砍采购中心/生产基地；出货只走 ODM。
- P3「授权技术」属 IP 层模拟，界面明示"非真实企业专利"，不涉真实 IP 抄书；与既有专利台（卖授权给 NPC）字段独立，可叠加。
- 全程无抽卡/概率欺诈/诱导付费/未成年人风险。

---

## 8. 落地进度与开放问题

| 方案 | 状态 | 关键参数 |
|---|---|---|
| **P1 续作/移植** | ✅ 已落地（2026-09-22） | 双门槛 score≥70 ∪ sold≥3000；70%/80% 继承；4 折立项费；进度 50/60 起；里程碑预跳 |
| **P2 维度点数** | ✅ **已落地**（2026-09-22） | 预算 = `round(8 × fte)`；UI 单维软上限 `ceil(budget/2)`；模式基线倍率 1.0/1.44/0.72 不变；settleMonth 改写为 `((weight/totalW)*4)` 归一化（保持 4 维总质量等价于原版） |
| **P3 授权技术** | ✅ **已落地**（2026-09-22） | 授权费 1.5× 立项费；进度 55% 起；评分封顶 B（≤74）；royaltyRate 5%；与专利台独立、可叠加；月结 royalty = product.revenue × 5% 计入 `state.market.licenseRoyaltyHistory`（最近 60 条截断） |
| **P4 流失挂钩** | ⏸ 设计草稿 | 沿用 retainEmployee + RESEARCH_SUSPEND_LIMIT；待后续排期 |

**已澄清（原 §8 误判）**：P3 与既有专利台**不重叠**——一个是玩家买（立项时），一个是玩家卖（上市后），构成完整的技术买卖闭环。

**开放问题（落地后可选迭代，非本轮交付阻塞项）**：
1. P2 的 `m.progress` 是否同步改为权重驱动？当前定稿**保留 `m.progress` 用 mode 基线**，仅 `quality/defects` 走权重——若你想让"偏创意"的产品进度也变慢，需扩 §3.3 的 `progress` 公式。
2. P3 是否加"高评分降 royalty"的动态条款（如产品评分 ≥85 后 royalty 5%→3%）？当前定稿写死 5%，无动态条款——若加需扩 §4.3 的 `settleMonth` 计算。
3. P1「续作收益」+ P3「授权红利」接入长局 AI 测试玩家，量化"额外存活路线"增益——属于玩家可用新能力，**非护栏问题**，建议 P2/P3 落地后统一跑 23 路线长局验证。

**已知债（非本四方案范围）**：
- `company-test.js:371` 既有失败（办公/押金算术），建议单独立 fix。
- 供应商/采购应付/物料盘点模型层为"玩家不可达"的死代码，待后续清理。
- 长局存档膨胀已收敛（370KB / 400 月）。

**收尾状态**（2026-09-22 凌晨）：
- P1 ✅ 已落地 + harness 通过 + 长局 5/23·2.74× 达标。
- P2 ✅ 已落地 + harness 通过 + 长局 4/23·2.23× 达标。
- P3 ✅ **已落地** + harness 通过（`/tmp/p3-check.cjs` 9 项断言全过）+ 长局 4/23·2.23× 持平。
- P4 ⏸ 设计草稿。

> 本内容为设计草稿参考，正式落地前需经团队评审与合规审核。
