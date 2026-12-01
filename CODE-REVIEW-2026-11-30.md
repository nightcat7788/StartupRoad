# 深度代码审查报告 · 中关村启示录 2 重制版（zgcv2）

> 日期：2026-11-30 · 基线：当前工作区（HEAD `a72c6d6` + 381 行未提交改动）
> 方法：4 个并行审查代理（市场运营模型层 / 财务人才地产系统层 / UI 与存档事务 / 测试与构建发布链）+ 主代理逐条独立复核。
> UI 层代理两次因网络中断失败，其静态扫描与动态验证由主代理亲自完成。
> 所有探针只写 `%TEMP%\zgc-review\`，仓库内零写入。
> 分级：P0=发布门禁失效 / 测试链假通过 · P1=严重功能或金额错误 · P2=局部体验与一致性
> 标注说明：**[已复核]** = 主代理独立复现；**[代理实测]** = 仅代理复现、主代理未独立验证。

---

## 修复状态（2026-12-01 更新）

**P0 × 1、P1 × 16 已全部修复**；P2 修复 16 条、修正 3 条、留决策 1 条、其余为低优先级工具链改进（未动）。
每条修复都先独立复现、再修、再做变异验证（撤掉修复 → 对应测试必须变红）。下文「原始审查」部分保持原样作为记录。

### 修复过程中对审查结论的修正（原报告不完全准确之处）

| 原结论 | 复核后的事实 |
|---|---|
| P2「债务口径三处不一致」 | `totalAssets` 直接复用 `companyRanking`，两者**不可能**不一致。真实缺陷是扣除式漏了办公欠租/区域欠费/租赁欠费三笔（实测漏扣 81,000）→ 净资产被**高估**。已修 |
| P2「净退税被 Math.max 吞掉」 | 纯返还月在真实数据下几乎不成立（`应收回款` 本身应税）。按低成本顺手去掉了 `Math.max`，未单独验证 |
| P2「淘汰余货可花 3 万重新上市」 | 该场景下 `relaunch` 被"只有已退市才能重新上市"**拒绝**——真实缺陷是 `obsolete` 状态被所有出清路径拒之门外，余货彻底卡死。已修（`retire` 接受 `obsolete`） |
| P2「分部欠租即关停」 | 这是**有测试守护的有意设计**（"不留死账"）。真实缺陷 narrower：分部结算排在月结**最前面**、早于全部收入。已修时序（挪到收入之后），**规则不变** |
| P1「只读副作用改变结局 +2.7%」 | 事实成立，但幅度是代理夹具上的数字；主代理把同样的只读调用注入长局后汇总指标不变。决定世界线的懒初始化已挪进 `ensure` |

### 重写工具时新发现并修复的缺陷（原审查未列）

- `ProgressionGame.addMilestone` 从未导出 → `estate.js`/`operations.js` 两处里程碑（收购整个中关村、资质认证）永远不会被记录
- `MarketGame.contestCooldownMonths` 未导出 → 争夺客户确认框显示"**undefined** 个月内不可再争夺"
- `ui-sweep`/`layout-pathology` 对**所有**"按钮点击后崩溃"天然是盲的：玩家动作都经 `runAction` 吞异常后走 `console.error`，不触发 `Runtime.exceptionThrown`。已补 `console.error` 收集
- 空转支出（A8）在手项目/在手订单时也被扣——"活跃经营路线零影响"的注释与事实不符

### 留给产品决策（未改）

- **专利「绕开设计」概率**：函数名是千分比(‰)，实际月概率 0.002%–0.012%（60 月×3 家累计 ≈0.36%）。按 ‰ 修正会变成累计 **30%–89%**，与"可能被绕开"的设计意图冲突。旧值可能是有意的"极小概率"，函数名才是笔误——没有证据判断哪个是本意，**已撤回改动**并在代码处加注释说明现状
- **减法 A 导航方案**：已按你的决定保留 23 tab，缺口已补（旧档审批清空、注释对齐事实、导航回归测试）。绩效评估页仍无入口——若要恢复需同时恢复 tab、目标链登记与测试

### 未动的低优先级项

工具链类：`gameplay-loop-audit`/`legibility-floor` 写死 `/tmp`、`puppeteer-core` 死依赖、打包输出路径、`LEAD_CEILING` 两次上调、`ui-sweep` 固定等待余量。数值类：多项费用未挂 `eraIndex`、外资 NPC 产品 ¥900 兜底定价、`dealerYearly` 写而不读（已封顶 3 年）、B-2/B-3 残留、`npcReleases` 存档体积、模拟授权抽成漏算渠道销售。这些不影响正确性或属设计取舍，建议下一轮处理。

### 顺手修掉的工具链项

- **Chrome profile 泄留 `%TEMP%`**：链内全部 11 个浏览器脚本 + `ui-sweep`/`layout-pathology` 都用 `cleanupProfile(profile)`（Windows 带 EBUSY 重试）。实测全链跑完 `zgc-*` 目录增量为 0；本机累积的 468 个残留目录已清，`%TEMP%` 8.8GB → 1.2GB
- **共享客户端退出守卫改为 `connect()` 时启用**（而非 import 即生效）：否则只用 `cleanupProfile` 的巡检脚本会被误判成"没走到 PASS"而永远 EXIT=1——给 `layout-pathology` 加清理时踩到。P0 防护语义不变：用 `connect()` 的测试没调 `done()` 仍 EXIT=1
- `release-safety-test` 的 `close()` 用一次性 wait，未加 `maxRetries`（Windows 并行负载下仍可能偶发 EBUSY 误红，低优先级）；链外的 `r11-lowend-probe`/`playtest-*` 尚未迁到 `cleanupProfile`

---
## 摘要

| 维度 | P0 | P1 | P2 |
|---|---|---|---|
| 测试与发布链 | 1 | 7 | 7 |
| 市场与运营 | 0 | 5 | 11 |
| 财务 / 人才 / 地产 / 系统 | 0 | 3 | 15 |
| UI 层 | 0 | 1 | — |
| **合计** | **1** | **16** | **33** |

**最要紧的五件事：**

1. **发布门禁会假通过**：Chrome 中途死亡时浏览器测试以退出码 0 静默结束，整条链照常报绿。
2. **「跟随降价」按钮必崩**：三选一的竞争应对里有一个点下去必抛异常，事件卡死。这是上轮恢复竞争态势页后暴露、上轮试玩没测到的缺陷。
3. **「零玩法损失」的导航减法不成立**：绩效评估页无任何入口；旧档里残留的审批请求永不过期、无处处理。且页内入口与合并内容没有任何测试守护。
4. **营业收入口径错位**：贷款、融资、卖楼都被算成营业收入，波及年度目标、高新返还、股权池、年报。
5. **上轮修复留下的两个尾巴**：「说到做到」成就因 A-1 归档而永久不可达（上轮引入的回归）；C-1、C-3 两个修复没有任何回归测试（变异体跑完整链存活）。

**基线漂移（非缺陷）**：长局领先倍数从 2.89× 变为 2.33×，存活仍 14/24。原因是未提交的「NPC 资本追赶」新机制按设计生效。入库后请同步更新 `.workbuddy/memory/MEMORY.md` 的护栏基线。

---

# P0

### [P0] Chrome / 调试连接中途死亡时，浏览器测试退出码为 0，整条链假通过 **[已复核]**

- **位置**：14 个浏览器类脚本的 CDP 客户端都没有处理连接关闭——`remake/browser-test.js:8-16`、`remake/talent-browser-test.js:5-11`、`remake/release-safety-test.js:8-15`、`layout-width-test.js:12-21`、`package-remake-test.mjs:34-53`、`tools/ui-sweep.mjs:32-47`、`tools/layout-pathology.mjs:38-47` 及其余 6 个 `*-browser-test.js`。
- **机制**：`send()` 把回调放进 `pending` 等响应；连接一断，没人拒绝它，事件循环空了，进程正常退出。
- **实测**（隔离副本，在 `client.open()` 后杀掉 Chrome）：
  ```
  变异体：EXIT=0  耗时 829ms   输出 0 行
  对照组：EXIT=0  耗时 1634ms  输出 1 行（SIMPLIFIED GAMEPLAY PASS）
  ```
- **影响**：Chrome 崩溃、被杀、机器休眠都会触发。该步零断言执行，链上后续步骤照跑，`release:gate` 报绿。这是整条链唯一的假通过口子（`package.json` 的 `&&` 链本身没有管道，不会掩盖退出码）。
- **修复方向**：客户端在连接关闭时拒绝所有挂起请求，之后的 `send` 直接拒绝；测试结尾没走到 PASS 就置 `process.exitCode=1`。

---

# P1

## A. 玩家可感知的功能与金额错误

### [P1-A1] 竞争事件「跟随降价」必崩 **[已复核]**
- **位置**：`remake/market.js:640`——`catalog(state).forEach(function(p){p.record.price=…})`，而 `catalog()` 返回项只有 `key,id,source,name,price,inventory,status`，没有 `record`。
- **实测**（真 Chrome，点击按钮 → 确认）：
  ```
  点击前 {cash:990000, price:80, resolved:false}
  点击后 {cash:990000, price:80, resolved:false}
  弹窗：「操作失败，已恢复经营进度」
  console: TypeError: Cannot read properties of undefined (reading 'price')
  对照「保持价格」→ resolved:true
  ```
- **影响**：只要有在售产品，三选一里这个选项必失败，事件无法以降价解决。`market-test.js:239` 只测了 `'ads'`。
- **修复方向**：改用 `item(state,p.key).record`；改价后对自研品回写 `priceMultiplier/pricedYear`（同 `setOwnPrice`）；补三个策略各一条测试。

### [P1-A2] 「营业收入」口径错位：贷款、融资、卖楼都算营业收入 **[已复核]**
- **位置**：`remake/report.js:289/293`（`annualGoalStatus` 累加 `r.months[].income`）；`remake/cash.js:21-25`（`Cash.close` 把全部流入汇总进 `income`，不分类别）。
- **实测**：零经营收入，仅入账「银行贷款 40 万 + 股权融资 30 万 + 资产出售 20 万」：
  ```
  6月账本行 income = 900000   inflow = {"银行贷款":400000,"股权融资":300000,"资产出售":200000}
  annualGoalStatus：actual = 900000  progress = 90%
  ```
- **影响**：再借 10 万即判达成，白拿 ¥5,000–15,000 奖励 + 声望 +3。company.js 里还有 `银行放款/证券卖出/理财赎回/股权退出/存单取回` 等十余种非经营流入同被计入。同一口径还波及：年报「年度营业收入」（`report.js:211`）、高新返还基数（上月借 100 万，下月白得 19,800）、股权池（`talent.js:305-307`）。
- **归因**：口径缺陷先于上轮存在；上轮 A-3「在途流水并入」没有引入它，但把它延伸到了 12 月当月——是上轮修复没看到的盲区。
- **修复方向**：增值税已有 `TAXABLE` 白名单区分经营/非经营流入，年度目标、年报、高新返还、股权池四处改用同一口径。

### [P1-A3] 「说到做到」成就永久不可达（上轮 A-1 引入的回归）**[已复核]**
- **位置**：`remake/system.js:35`（test 读 `report.annualGoal.settled`）；`remake/report.js:314-315`（上轮改成结算后归档并把 `annualGoal` 置 `null`）。
- **实测**：
  ```
  目标结算后 annualGoal = null   annualGoals = [{"year":1991,"met":true,"settled":true}]
  SystemGame.achievements() 里 annual-goal = {"complete":false}
  再设下一年目标后 annualGoal.settled = undefined
  ```
- **影响**：¥5000×年代 + 荣誉 3 的成就永远领不到。上轮修 A-1 时没检查谁在读这个字段。
- **修复方向**：test 改读 `(s.report.annualGoals||[]).some(g=>g.settled&&g.met)`；在 system-test 补断言。

### [P1-A4] 路线定价乘数在发布时丢失，次年重挂把「性能领先/高性价比」弹回基准价 **[代理实测]**
- **位置**：`remake/operations.js:1148`（`release()` 没复制 `project.priceMultiplier`）；`:1437`（`repriceProducts` 用 `(p.priceMultiplier||1)`）。
- **实测**（代理）：
  ```
  performance 发布价 1320 → 次年 1200（应 1442）；参考价仍含 ×1.2
  value       发布价 940  → 次年 1200（+28%），需求 −23%
  ```
- **影响**：长局只跑 balanced，`price-will-test` 只测手动改价，都测不到。月度重点「统一调价/让利」同根（`operations.js:1401-1410`）。
- **修复方向**：`release` 写入 `priceMultiplier`；旧档在 `ensure` 按 `price/(basePrice×eraIndex(pricedYear))` 回填。

### [P1-A5] NPC 包销回款按「价格 × 费率²」，预览承诺的是「价格 × 费率」**[代理实测]**
- **位置**：`remake/market.js:1168`（`unitPrice:q.unit` 已是 price×rate）→ `:1188` → `:1091`（`revenue=count*(unitPrice||price)*rate`）。
- **实测**（代理）：预览月回款 20,746，实结 17,012；12 个月 248,952 vs 204,144（−18%）。经销商渠道同口径正确。
- **修复方向**：签约时 `unitPrice:product.price`，或结算时 rate 传 1。

### [P1-A6] 硬件售后按「最近 12 个有销量的月份」而非「最近 12 个自然月」计提 **[代理实测]**
- **位置**：`remake/operations.js:1466`（`salesHistory.slice(0,12)`）。
- **实测**（代理）：3 年前停卖的产品仍计提 `covered=1200 cost=45216`；硬件路线 516 个月多计提 930,259（12.8%）。
- **修复方向**：按行 `date` 解析年月，只取最近 12 个自然月。

### [P1-A7] 三个出身被动只写不读 **[代理实测]**
- **位置**：`remake/progression.js:218/220/221`（定义 `overseasBonus/researchDiscount/keyAccountBonus`）；全仓读取处为 0。
- **影响**：开局选择页承诺的「海外 +15%」「立项 9 折」「大客户信任 +6」是空话，5 个出身里 3 个的卖点无效。
- **修复方向**：在对应报价函数里乘上，或删文案。

### [P1-A8] 新增「空转支出」扣费点没有 quote、不进月结预览，且误伤在手项目 **[代理实测]**
- **位置**：`remake/company.js:374-378`（未提交改动）；`monthEndPreview` 无对应项。
- **实测**（代理）：预览 `cashAfter=955390`，实结 `945590`，差 −9,800；已启动商业项目未完成的玩家也被判「无主营业务」。
- **影响**：违反「新增扣费点必须配纯读 quote」。月结弹窗每月多报 9000×物价指数。
- **修复方向**：抽 `idleFeeQuote` 计入预览 `fixed`；判定加 `!state.current` 与无 open 订单条件。

### [P1-A9] 状态栏「现金跑道」漏算办公租金，高估 413% **[已复核]**
- **位置**：`remake/app.js:847`——`CompanyGame.officePlan ? CompanyGame.officePlan(state).rent : 0`，但 `CompanyGame.officePlan` 运行时未导出（真实导出的是 `officePlans`）。
- **实测**：工资 1,310 / 租金 5,400 → 状态栏显示跑道 **457 个月**，真实 **89 个月**。
- **影响**：防御式写法让它不崩，但租金项恒为 0。租金越高偏差越大，正好在玩家最需要警告时失灵。
- **修复方向**：改调 `CompanyGame.officeRentBillable(state)`。

## B. 导航减法（未提交的「减法 A」）

### [P1-B1] 「零玩法损失」不成立：绩效页无入口，旧档审批永不过期 **[已复核]**
- **背景**：工作区未提交改动含一轮「全面对导航减法（40→26 子视图）」，把上轮 C-2 恢复的页集重新组织。注释声称「零玩法损失」。
- **实测**：
  ```
  当前 tab 栏 = 23 个（注释写 26）
  已内嵌进复合页、真可达：大客户→订单交付；月结账目→财务复盘；年度荣誉→年度总结
  只剩路由死分支、全站无入口：companyGovernanceView（权限审批）、performanceView（绩效评估）
  旧档残留审批请求 6 个月后：{"id":"REQ-OLD","expires":2,"status":"pending"}（纹丝不动）
  ```
- **影响**：
  - 治理审批在新代码里已整体下线（`settleGovernance` 从月结摘除），新档不受影响；但**旧存档里卡着的审批永远悬着，无处处理**。
  - 绩效评估页仍有完整的渲染与操作代码，但玩家到不了。
  - `app.js:22` 的「零玩法损失」注释与事实不符。
- **与上轮的关系**：这是产品决策层面的方向反复——上轮按你的决定恢复了全页集，这轮未提交改动又收回去。审查不评判哪个方向对，只指出声明与事实不符。
- **修复方向**：先定夺是否保留减法 A。若保留：删掉 `performanceView` 死代码或给它入口；读档时把 `governance.pending` 清空并记编年史；修正注释。

### [P1-B2] 页内入口与合并内容没有任何测试守护 **[代理实测]**
- **位置**：`remake/operations-browser-test.js`（17 处 tab 数断言被同步改小）；`remake/talent-browser-test.js:27-33`。
- **实测**（代理变异）：
  ```
  「查看决策日志」按钮改指错误视图：60 步 · 变红 0
  代理页删掉内嵌的海外市场模块：60 步 + ui-sweep · 变红 0
  ```
  隐藏页仍被测试直接调 API 进入并断言内容，所以全绿；玩家能不能点到没人验证。
- **旁证**：仓库原版 `talent-browser-test.js` 的 PASS 文案仍是「全页集入口恢复（2026-11-29 C-2）」，而它现在断言的是精简页集——同一个测试文件在一周内被两次改绿。
- **修复方向**：为每个合并视图补一条「点按钮后到达」的断言；巡检工具按全部视图而非 tab 栏枚举。

## C. 测试与工具链

### [P1-C1] 上轮 C-1、C-3 两个修复没有任何回归测试 **[代理实测]**
- **实测**（代理变异，各跑完整 59 步）：
  ```
  M4  去掉 12 月年检预览（fixed+=licenseAudit → fixed+=0）：变红 0
  M11 恢复 v1 老档 +80 万：变红 0
  ```
- **影响**：上轮我用一次性探针验证后就把探针删了，没有固化成测试。这两个 bug 回潮时门禁不会响。
- **修复方向**：补「12 月持牌时预览现金 = 实结现金」「导入 `{version:1}` 存档后现金不变」两条浏览器断言。

### [P1-C2] Windows 新 clone 上 `bundle-remake.mjs --check` 必败 **[代理实测]**
- **位置**：`tools/bundle-remake.mjs:51`（读源不规范化换行）、`:140-143`（逐字节比较）；仓库无 `.gitattributes`。
- **实测**（代理，`-c core.autocrlf=true` clone）：`EXIT=1`，59 步停在第 3 步 `bundle.css 与源文件不一致`。
- **影响**：本机工作区是 LF 只是碰巧。任何人在 Windows 上新 clone 都过不了门禁；重新构建再提交会让 `index.html` 与 `.gz` 随构建者环境来回翻。
- **修复方向**：加 `.gitattributes`（`* text=auto eol=lf`）；`--check` 两边都规范化后再比。

### [P1-C3] `ui-sweep` / `layout-pathology` 在页面抛未捕获异常时仍然 PASS **[代理实测]**
- **位置**：`tools/ui-sweep.mjs:86-100、209-212`；`tools/layout-pathology.mjs:164-172`（只打印不计入 problems）。
- **实测**（代理变异，人才页渲染函数开头 `throw`）：`UI SWEEP PASS`，人才下面巡检的其实是上一个模块的 5 个 tab。
- **影响**：`release:gate` 最后一步给的是假保证。
- **修复方向**：把页面异常计入 `problems`；主导航点击后校验内容确实换了模块。

### [P1-C4] `tools/optimize-webp.mjs` 有损覆盖已跟踪美术、非幂等、低于项目自己的画质线 **[代理实测]**
- **位置**：`tools/optimize-webp.mjs:15、37、114`；`tools/bundle-remake.mjs:132` 的报错直接提示去跑它。
- **回答两个关键问题**：它**不会**覆盖 `_assets/` 母版（母版本机存在、未被碰）；工作区 11 个 `.webp` 的 M 状态与它的行为完全吻合（被改的正好是 13 张被引用图里所有 ≥350KB 的）。
- **实测**（代理）：
  ```
  remake/assets：HEAD 16.095MB → 工作区 3.556MB
  PSNR（HEAD vs 工作区）11 张全部 31.80–38.03 dB；项目自己的线 MIN_PSNR = 40.0
  连跑三次：district-map-master 550202 → 535430 → 532900 → 531982
  ```
- **影响**：提交前可 `git checkout` 恢复，提交后只能从历史找回。每重跑一次，三张主地图继续劣化。与已有的 `optimize-assets.py`（从 PNG 母版出图、PSNR 阶梯）是两套互相冲突的口径。
- **修复方向**：默认干跑、加 `--write` 才写；以 PNG 母版为输入沿用 PSNR≥40 阶梯；记录「已优化」标记防重复编码。

### [P1-C5] UI 动作层 85/403 个导出没有任何测试调用 **[代理实测]**
- **涉及核心流程**：研发主线（`startProduct/releaseProduct/setDevelopmentMode…`）、用人（`promoteEmployee/raiseEmployee/retainEmployee/giveBonus/confirmGrantEquity`）、经营（`runCampaign/respondCompetition/setAutomation`）、财务（`resolveReceivable/resolvePayable/saveSafetyCash/confirmAnnualGoal`）。
- **旁证**：`respondCompetition` 从未被测试调用，正是 P1-A1 能长期存在的原因。
- **全仓统计**：1,072 个导出里 243 个零引用；`SaveCodec` 5 个导出全部零引用。

### [P1-C6] `export-integrity-check.mjs` 有五类漏报 **[代理实测]**
- **位置**：检查清单缺 `system.js/save-codec.js/audio.js`；定义名不分作用域；花括号匹配不跳过注释和字符串。
- **实测**（代理 11 个变异）：导出块引用未定义的函数被改名 → 抓到；定义被挪进另一函数体 / `SystemGame` 导出块坏引用 / `SaveCodec` 导出块坏引用 / 直接赋值式导出的定义消失 → **全部漏报**。
- **影响**：浏览器测试能兜住其中三类（页面加载即红），实际风险是这个工具给的安心感大于它的覆盖。

### [P1-C7] `release-health-probe.js` 在断言一个产品里已不存在的老档行为 **[代理实测]**
- **位置**：`remake/release-health-probe.js:97-107`，且被 `package.json:12` 纳入 `release:gate`。
- **实测**：它在脚本里自己复刻 v1 迁移规则再断言自己（`old.cash + 800000`），从不调用产品代码。上轮 C-1 删掉补偿后它照样通过。
- **修复方向**：移出 `release:gate`，或改成通过真实入口断言。

---

# P2（33 项，按主题归并）

**财务口径与账目（6）**
- `report.annual` 封顶 12 条，终局荣誉数与评分被截断（旧年报集中在 12 年前时，年度荣誉计 0 分，可降档）。**[代理实测]**
- 债务口径三处不一致：企业排名漏扣办公/区域/租赁三笔欠租（实测差 81,000），净资产目标少扣欠息。**[代理实测]**
- 月结预览还漏四类确定性收支：分部租金、股权池、经营节余、高新年审；`Math.max(0,tax)` 吞掉净退税。**[代理实测]**
- 增值税「暂欠」不入账，次月不补扣。**[代理实测]**
- `equityPoolPaid` 没实付也累计。**[代理实测]**
- `annualGoalStatus` 在 12 月月结前就给终判（上轮 A-2 只修了 1–11 月）。**[代理实测]**

**地产（4）**
- 甩卖接盘：`distressQuote` 空引用，托管循环在 A-02 抛错后中断，永远到不了 C-01。**[代理实测]**
- 整楼冠名不可达，启用后违约罚金无现金校验（现金可转负）。**[代理实测]**
- 分部「欠租即关停」先于当月收入，15–22 万设立费沉没。**[代理实测]**
- 租入物业流水金额用名义押金（2024 年仍记 −500,000）。**[代理实测]**

**市场与运营（6）**
- 时代淘汰品余货无出清路径，且可花 ¥30,000「重新上市」次月再淘汰。**[代理实测]**
- 订单补救「紧急采购」绕过 NPC 产品库存上限。**[代理实测]**
- 模拟授权抽成永远收不到渠道销售（结算顺序问题）。**[代理实测]**
- 专利「绕开设计」概率口径小 100 倍，机制形同虚设。**[代理实测]**
- 外资 NPC 产品无原型，按 ¥900 兜底定价，比国产同类低 4–6 倍。**[代理实测]**
- 存档体积：615 条 released 的 NPC 记录永不退市；订单与交付同对象双份序列化（硬件路线 516 月 1,465KB）。**[代理实测]**

**上轮修复的残留（2）**
- B-2 残留：收购瞬间挂牌价被价格带抬 2–7 倍且预览不显示；收购品 0 销量可获年度最佳。**[代理实测]**
- B-3 残留：无负毛利，但较低档 82 项全部压在 2.50×，较高档中位（2.62×）低于中等档。**[代理实测]**

**一致性与文案（4）**
- 办公到期文案说「已冻结招聘」但实际未冻结（判据是「到期+欠租」）。**[代理实测]**
- 流派「地产大亨」在终局年代不可达（名义值对比挂指数的资产）。**[代理实测]**
- 复制损耗文案「约 2.5%」实际 1.55%；多项费用未挂 eraIndex（2026 年实际便宜 ×6）。**[代理实测]**
- `relations` 无上限（99 → 109）。**[代理实测]**

**测试与构建（9）**
- `--check` 不校验 `.gz` 和 `?v=`。**[代理实测]**
- 重复导出键检查易被注释/字符串绕过，且只查 `GameRemake`（模型层现有重复：`OperationsGame.settleMonth`、`themeUnlocks`、`EstateGame.regions`）。**[代理实测]**
- `package-remake-test` / `release-safety-test` 收尾清理在 Windows 并行负载下约 1/9 概率 EBUSY 误红。**[代理实测]**
- 两处断言在复述实现（B-3 的 80000、2.5/3.2/4.0 常量）；`LEAD_CEILING` 两次随实测值上调（8→9→10）。**[代理实测]**
- 固定 `wait(500)` 余量只有 4–6 倍。**[代理实测]**
- 测试把 Chrome 配置目录泄留在 `%TEMP%`（当前 350 个目录共 5.8GB，11 个脚本从不清理）。**[代理实测]**
- 两个工具把输出写死 `/tmp`，在 Windows 上坏掉。**[代理实测]**
- 打包输出到仓库同级 `..\release`，而 `.gitignore` 忽略的是仓库内 `release/`；版本号写死、无提交号。**[代理实测]**
- `puppeteer-core` 死依赖；README 过期；`qa-review-*` 目录未忽略。**[代理实测]**

**存档与防御（2）**
- `save-codec.js` 存档无校验：4,000 次单字符变异中 15 次解出「合法但不同」的对象（与 HEAD 相同，非回归）。建议信封加 hash。**[代理实测]**
- `cash.js:15-18` 写入不校验 category，`Cash.change(5)` 会产生无类别流水并在读档时抛错（生产代码无此调用）。**[代理实测]**

---

# 已验证无问题（专门测过，不必再查）

- **账必平**：6 条路线 × 516 月 `|opening+net−closing|` 最大为 0；5 出身 × 3 路线同样为 0；无非有限字段、无「未分类变动」。
- **随机源**：模型层 0 处 `Math.random/Date.now/performance.now`（`market.js`/`audio.js` 各 1 处命中均为注释文字）。
- **不变量**：逐月无 NaN/Infinity、无负库存、无负 NPC 资产、份额和为 100 且不越界。
- **成本下限**：5 轨 × 3 年均等于 `round(basePrice×eraIndex×copyCostRate)`，与 `product.price` 无关。
- **导出表完整性 [已复核]**：运行时真实导出表交叉验证——`GameRemake` 403 个导出键、361 个内联 onclick 调用全部有导出、628 个顶层函数零重复定义、零悬空引用；跨模块仅 `CompanyGame.officePlan` 1 处未导出（即 P1-A9）。*注：主代理前几轮静态扫描报出的「37 个未导出」是扫描器不认识 `window.X.foo=foo` 写法造成的误报，已用运行时表纠正。*
- **恢复页面的渲染健康 [已复核]**：12 个页面 × 1280/390/320 三视口共 36 次切换，零运行时异常、零横向溢出、零竖排文本。
- **`Cash.change` 类别**：10 个文件 157 处全部传字符串。
- **预览纯读**：70 个 quote/preview 在 hydrate 后的状态上 JSON 快照不变（唯一例外 `ordinaryQuote` 首次调用补写 `seatAllocations`）。
- **save-codec**：3,920 组字节级往返无损；与 HEAD 实现逐字节一致；旧 `lzw-utf16-v1` 存档可读；23 类损坏输入 0 抛错。
- **repairIds 入口**：load、loadStartSlot、loadSaveSlot、import、legacy migration 全部经 hydrate 调 `repairIds`。
- **年度目标在途流水**：奖励在判定之后才入账，不会自计；share 类不加流水。
- **只读副作用 [已复核，幅度修正]**：`npcState` 懒初始化确实改变 NPC 世界线（首个月结前读不读竞争页，首批 NPC 发布不同）——违反「同存档可复现」。但代理报的「+2.7%」是其夹具上的数字；主代理把同样的只读调用注入长局测试后汇总指标（14/24、2.33×）不变。差异取决于首次调用时点，非固定幅度。归入 P1 关注项，建议把初始化挪进 `MarketGame.ensure`。
- **办公四档 / 股权 / 绩效淘汰下线 / 净资产名义值 / landIndex 与 rentIndex 独立**：均符合铁律。
- **`playtest-server.mjs` 路径穿越**：19 个向量全部挡住。
- **三道核心护栏有效**：月结失败回滚、双窗口冲突、LZW 往返——对应变异体各自被且仅被 `release-safety-test` 抓住。
- **空测试扫描**：60 个进程的运行时探针 + 静态扫描，未发现 `assert(true)`、`assert(函数)`、`assert(Promise)` 等恒真断言。
- **bundle 构建**：连跑两次 5 个产物逐字节相同；`?v=` 稳定；`.gz` 与源一致。
- **全链真跑**：`npm run test:remake` EXIT=0，59 步全部执行，252 秒。

---

# 修复优先级建议

1. **今天就做**（都是小改，但影响面大）：
   - P0：CDP 客户端加连接关闭处理 + 无 PASS 即失败
   - P1-A1：`respond('price')` 改用 `item(state,p.key).record`
   - P1-A3：成就 test 改读 `annualGoals`
   - P1-A9：状态栏跑道改调 `officeRentBillable`
   - P1-C2：加 `.gitattributes`
2. **入库前必须定夺**（涉及未提交改动）：
   - P1-B1/B2：减法 A 是否保留；保留则处理绩效页死代码、旧档审批清空、页内入口测试
   - P1-C4：`optimize-webp.mjs` 默认干跑；已劣化的 11 张图是否 `git checkout` 恢复后走 PSNR≥40 阶梯
   - 长局护栏基线更新为 2.33×
3. **本周内**（口径统一，一次改四处）：
   - P1-A2：经营/非经营流入白名单，年度目标、年报、高新返还、股权池共用
   - P1-C1：把上轮的一次性探针固化成 C-1、C-3 回归测试
   - P1-A4/A5/A6：定价乘数、包销回款、售后计提（每条都补对账断言）
4. **下一轮**：
   - P1-A7/A8、P1-C3/C5/C6/C7
   - P2 按主题批量处理

> **铁律提醒**：改源码后必跑 `node tools/bundle-remake.mjs` → `npm run test:remake`。数值改动后跑 `long-run-balance-test`，基线 14/24 存活、领先 2.33×（新）、上限 10×。新增 UI 动作必须补「点按钮 → 断言状态与存档」的测试——`respondCompetition` 零覆盖正是 P1-A1 长期存在的原因。
