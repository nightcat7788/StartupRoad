# 游戏代码全面审查 · 2026-09-21

审查范围：`remake/` 全部核心模拟模块（rng / cash / history / progression / report / estate / operations / market / company / talent / system）+ `app.js` 月结主流程。
审查方式：静态阅读 + 定向 grep + 实跑探针（516 月长局存档体积测量，探针已删除）。
对照基线：`npm run test:remake` EXIT=0，存活 3/23，领先 1.87×（护栏：≥2 存活、≤8× 领先）。

结论先行：**没有致命逻辑错误，没有经济崩坏，随机性与单点出口约定全部守住了。** 真正值得动手的只有一类问题——**长局存档无上限膨胀**，它会实打实地在沙盒无限模式下把存档撑爆。其余是可维护性债和已挂账的 backlog。

---

## P1 · 必修（长局会真的坏掉）

### 1. `market.js` — NPC 发布列表只增不减，存档线性膨胀

- **path**：`remake/market.js`
- **start_line / end_line**：213 / 219
- **category**：内存与存档 / 长线稳定性
- **severity**：P1

`settleNpcReleases` 每 6 个月为每个对手 push 一条 `npcReleases` 记录，状态从 `announced` 变 `released` 后**永远留在数组里**。全文件只有 ensure 时的一次初始化赋值，没有任何 filter / slice 清理。

实测（`_probe_save.cjs`，地产线跑满）：

| 月数 | 存档体积 |
|---|---|
| 60 | 265 KB |
| 120 | 389 KB |
| 240 | 687 KB |
| 297（该线破产） | 815 KB |

**增速 ≈ 2.3 KB/月，外推 516 月 ≈ 1.3 MB。** 其中 `market.npcReleases` 在 297 月时已累积 **511 条**。

为什么这是硬伤：`app.js` 三个存档槽 + legends 共享 localStorage 约 5 MB 配额。单槽 1.3 MB × 3 = 3.9 MB，已经贴着墙。而 `progression.js` 的 `continueSandbox` 允许通关后无限续玩——那时没有 516 月上限，最终必然撞 `QuotaExceededError`。`app.js:36` 已经识别了这个错误名，但处理结果是"弹错误提示"，玩家的进度就是存不进去。

**修改建议**（单点，别改别处）：

```js
// market.js settleNpcReleases 末尾，与 npcReleaseHistory 的 slice(0,60) 并列
m.npcReleases = m.npcReleases
  .filter(x => x.status === 'announced' || (state.months - (x.releaseMonth || 0)) <= 24)
  .slice(0, 60);
```

保留 `announced`（还在生效）+ 24 个月内已发布（UI 要回看）+ 总量封顶 60，语义与同函数里 `npcReleaseHistory` 的口径一致。

---

### 2. `estate.js` / `report.js` — 历史数组零上限

- **path**：`remake/estate.js`（132 / 228 / 243 / 263 / 279 / 287 / 300 等 29 处 unshift）、`remake/report.js`（49 / 63 / 114 / 122 / 138）
- **start_line / end_line**：132 / 309（estate.js 全文）、16 / 138（report.js）
- **category**：内存与存档 / 长线稳定性
- **severity**：P1（estate）/ P2（report）

`estate.js` 全文 **29 处 `unshift`、0 处 `slice(0,N)` 截断**；`talent.js` 17 处 unshift、0 处截断。实测 297 月后的长度：

| 数组 | 297 月长度 | 上限 | 性质 |
|---|---|---|---|
| `estate.tenantHistory` | 222 | 无 | **按单元 × 按月**，楼宇越多涨越快 |
| `estate.history` | 180 | 无 | 事件驱动，量级中等 |
| `report.chronicle` | 121 | 无 | 事件驱动，量级中等 |
| `estate.leaseHistory` | 0 | 无 | 有租约才涨 |
| `talent.history` | 24 | 无 | 低频，可控 |

对照做得对的地方：`report.months` 截 60、`report.rankings` 截 24、`system.notifications` 截 200、`npcReleaseHistory` 截 60、`competitorLifecycleHistory` 截 120、`aiDecisionHistory` 截 60——**说明截断是本项目既有惯例，estate / report.chronicle 只是漏了。**

**修改建议**：按既有惯例补齐，别自创口径。

```js
state.estate.tenantHistory = state.estate.tenantHistory.slice(0, 120);
state.estate.history       = state.estate.history.slice(0, 60);
state.estate.leaseHistory  = state.estate.leaseHistory.slice(0, 60);
r.chronicle                = r.chronicle.slice(0, 120);
```

加完后重跑 `npm run test:remake`（`report-test.js` / `estate-test.js` 里有 chronicle 相关断言，注意别截断用例依赖的条目）。

---

## P2 · 该修（防御一致性与可维护性）

### 3. `operations.js` — 读有防御、写无防御，不对称

- **path**：`remake/operations.js`
- **start_line / end_line**：83 / 96
- **category**：健壮性 / 代码一致性
- **severity**：P2

```js
var relationsBefore=((state.market||{}).relations)||0;   // 83：读了防御
state.market.relations=Math.min(100,relationsBefore+2);  // 84：写不防御 → 抛 TypeError
...
var relations=((state.market||{}).relations)||0;         // 92
state.market.relations=Math.max(0,relations+overdue.relations); // 93：同样
```

当前**生产路径不可达**：`app.js:936` 先跑 `MarketGame.settleMonth(state)`，`state.market` 必然已初始化。但 `settleCommercialProject` 是明写的"浏览器与长线测试共用单点出口"，任何新调用方（比如将来加个批量模拟或回放）都会踩。

**修改建议**：二选一，别留一半防御。推荐在函数入口补一行 `if(!state.market)state.market={};`，同时把 83/92 行多余的 `||{}` 去掉——要么都防，要么都不防。

---

### 4. `operations.js` — `state.history` 同样无防御且无上限

- **path**：`remake/operations.js`
- **start_line / end_line**：86 / 96
- **category**：健壮性
- **severity**：P3（量级小，与 #3 顺手一起改）

`state.history.unshift(...)` 每完成/逾期一个商业项目才 1 条，量级可控，但和 #3 同一段代码，改的时候一起收口。

---

### 5. 供应锁存在两套独立计数器，语义打架

- **path**：`remake/progression.js`（80 / 89 / 104）、`remake/operations.js`（246 / 354 / 401）
- **start_line / end_line**：progression 104 / 107、operations 246 / 246
- **category**：设计一致性 / 数值自洽
- **severity**：P2

- `progression.economy.supplyLockMonths` ← 历史事件选项 `supplyLock`、宏观策略 `applyMacro(state,'lock')` 写入
- `operations.supplyLockMonths` / `supplyLockMultiplier` ← 月度经营焦点「供应」写入

两个计数器各自累加、各自递减（operations 在 `settleMonth` 里 `--`，progression 在 `settleEconomy` 里减）。`effectiveSupplyMultiplier` 靠一行 `Math.min(locked, current)` 兜底：

```js
return e && e.supplyLockMonths>0 ? Math.min(locked,current) : locked;
```

**数值上没崩**——锁价期内取两者更小的那个，结果正确。但设计意图是隐含在 `Math.min` 里的，没有任何注释说明"两个锁并存时取更优（更小）的那个"。这是典型的"能跑但没人敢改"的债。

**修改建议**（机枢视角，推荐前者）：
- (a) 收敛为单一权威：以 `progression.economy.supplyLockMonths` 为唯一供应锁，operations 侧只读不写，月度焦点改为往 progression 写入；
- (b) 不改结构，就在 `effectiveSupplyMultiplier` 上方补三行注释写明优先级规则与"取小"的理由。

别两边各加一套逻辑。

---

### 6. `system.js` — 成就奖励写死名义值，早期过强、后期失效

- **path**：`remake/system.js`
- **start_line / end_line**：4 / 15
- **category**：经济体系 / faucet 年代对齐
- **severity**：P2

`reward` 全部写死名义值 5000—22000。对照 `nationalAnnualWage`：1984 年 961，2026 年 71590（74.5×）。

- 1984 年拿到 22000 = **全国年均工资的 22.9 倍**（等价于今天白拿 160 万）
- 2026 年拿到 22000 = **0.31 倍**（不到半个月工资，玩家完全无感）

同一个成就，早期是决定性资金，后期是噪声 faucet。这正是审查清单 #18/#19（成就与子公司 faucet 改比例制）没落地的一半。

**修改建议**：

```js
function rewardOf(state, base){
  var idx = window.ProgressionGame ? ProgressionGame.priceIndex(state.year) : 1;
  return Math.round(base * idx / 100) * 100;
}
// claim(): Cash.change(state, rewardOf(state, a.reward), "成就奖励");
```

或者更彻底地改比例制：奖励 = 当月经营额 × 百分比。后者符合 #18 的原意，但改动面大，先挂 `priceIndex` 是最小可行步。

---

### 7. `company.js` — 子公司与海外渠道的月度收支仍是名义值

- **path**：`remake/company.js`
- **start_line / end_line**：17 / 19（定义）、160 / 170（结算）
- **category**：经济体系 / faucet 年代对齐
- **severity**：P2（已知 backlog #19，未落地）

`acquisitionDefs.monthly`（7000 / 11000 / 17000）与 `overseasDefs.monthly` 写死。这两者是**永续 faucet/sink**——一旦挂上就每月跑，不挂 `priceIndex` 意味着它们相对经济规模逐年自动缩水，后期变成"占个位但不影响决策"的死系统。

**建议**：与 #6 同法挂 `priceIndex`。注意别挂 `eraIndex`（那是 `operations.js` 的口径），也别和 CPI 双重计（物料报价那条已踩过坑，见 MEMORY）。

---

## P3 · 已确认健康（不用动，但记下来以免以后误改）

### 8. `rng.js` — 干净

xorshift32 + FNV-1a，`Random.seeded` 幂等（预览 = 执行、SL 不可刷），`Random.roll/next` 推进种子。全量 grep 确认**生产源码 0 处 `Math.random` / `Date.now` / `performance.now`**；唯一匹配是 `operations-browser-test.js:490` 的测试计时器，不参与模拟。种子存在 state 里，可复现。

### 9. `cash.js` — 严格且自洽

`change()` 对非有限数直接 throw，`reconcile()` 把未知变动归为"未分类变动"，`close()` 保证 `开 + 净 = 收`。长线测试每回合断言 `Math.abs(opening + net - closing) < .01`，账必平——这条是整个经济模型最值得信任的地基。

### 10. `talent.js` — 年代对齐到位，负反馈闭环

`nationalAnnualWage` 六锚点线性插值（961 → 71590），`salaryAtYear = base × nationalAnnualWage(year)/961`，工资完全挂真实曲线。`candidateBatch` 用 `Random.seeded`（不再是 `(月份×常数)%100` 的可查表公式）。欠薪 → 士气降 → 连续两月 <30 离职 → 团队士气 −2 / 声望 −1，负反馈闭环完整。

### 11. `estate.js` 索引设计正确

`landIndex`（1984=1 → 2026=14）**独立**于 `rentIndex = priceIndex`（1 → 5.97），土地涨得比租金快——"早买地吃升值 + 长期收租，晚买地高门槛"的回报结构跨年代恒定，建安成本与租金同挂 `rentIndex` 保证回报周期恒定。这是全项目设计得最干净的一块，别去"统一"这两个索引。

### 12. `progression.js` — 兜底齐全，一处防御缺失

`ensure()` 字段兜底完整，`worldEffects` 三件套（demand / sentiment / purchase）已接入下游需求、证券收益率、采购价。唯一瑕疵：`totalAssets` 里 `ReportGame.companyRanking(state).find(x=>x.identity==='玩家').asset` 无 undefined 兜底，理论可抛；实际 ranking 恒含玩家，属防御缺失而非 bug。

### 13. `report.js` — 大部分有上限

`months` 截 60、`rankings` 截 24 都对；只有 `chronicle` 没截（见 #2）。

---

## 机枢视角：三条结构性判断

1. **真正的风险不在数值，在时间。** 这一轮查下来，经济模型（工资挂 `nationalAnnualWage`、租金挂 `priceIndex`、地价挂 `landIndex`、生产人工挂 `laborIndex`）四条线各自自洽，护栏也守住了。但所有"每月 unshift 一条"的数组都是时间的函数——43 年是 516 个月，沙盒模式没有上限。**P1 那两条必须在沙盒功能被玩家大规模用到之前修掉。**

2. **faucet 年代对齐还剩最后一块拼图。** 收入侧（门店销量、商业项目回款、地产租金）、成本侧（工资、租金、人工、物料）都挂了指数，只剩**奖励型与永续型 faucet**（成就 #6、子公司/海外 #7）还是名义值。这导致后期玩家对这些系统"无感"——不是数值太小，是它们不随世界长大。改法很轻：挂 `priceIndex`，别新造指数。

3. **供应锁的双份状态是"能跑但不敢改"的典型。** 数值结果正确（`Math.min` 兜住了），但设计意图只存在于一行表达式里。要么收敛成一份权威，要么把规则写进注释——**别留着让下一个人去猜**。

---

## 建议的处理顺序

| 序 | 项 | 改动量 | 风险 |
|---|---|---|---|
| 1 | #1 `npcReleases` 截断 | 1 行 | 低（不影响任何经济数值） |
| 2 | #2 estate / chronicle 截断 | 4 行 | 低（注意 `report-test` / `estate-test` 断言） |
| 3 | #3/#4 market 防御收口 | 2 行 | 极低 |
| 4 | #6 成就奖励挂 `priceIndex` | ~6 行 | 中（会改变早期现金流，需重跑平衡护栏） |
| 5 | #7 子公司/海外挂 `priceIndex` | ~8 行 | 中（永续 faucet，同上） |
| 6 | #5 供应锁收敛 | 中 | 中（语义重构，建议先补注释再决定是否收敛） |

**1—3 可以立刻做，做完跑 `npm run test:remake`；4—5 做完必须重跑长线平衡，看存活路线与领先倍数是否还在护栏内（≥2 存活、≤8× 领先）。**
