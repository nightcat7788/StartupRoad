# 深度代码审查报告 · 中关村启示录 2 重制版（zgcv2）

> 日期：2026-11-23 · 范围：全库当前工作区实况（remake/ 模型层 + UI 层 app.js/index.html/21 个 CSS + tools/ + 测试链 + 打包链），排除生成物 bundle.js/bundle.css/*.gz
> 方法：4 个并行深度审查代理（财务报告层 / market+operations / estate+talent+system / UI+工程链）+ 主代理逐条独立复现（node 探针只写 %TEMP%，真 Chrome headless CDP 实测，仓库零写入）
> 分级：P0=阻断/账目破坏/数据丢失 · P1=严重功能或金额错误 · P2=局部体验与一致性

## 摘要

| 维度 | P0 | P1 | P2 |
|---|---|---|---|
| 财务与报告（company/cash/report/history/progression） | 0 | 3 | 2 |
| 市场与运营（market/operations） | 0 | 3 | 2 |
| 系统/资产/人才（estate/talent/system） | 0 | 1 | 4 |
| UI 层与工程发布链（app.js/CSS/bundle/test） | 1 | 4 | 5 |
| **合计** | **1** | **11** | **13** |

**上一轮 3 个 P0 全部已修**（年度目标漏算 12 月、分部 ID 重号、存档配额）。本轮新增 1 个 P0：**测试链与存档格式脱节，npm run test:remake 在第 1 项浏览器测试即中断，其后 12 个测试从未执行**。

---

# P0 · 阻断

### P0-1 存档格式改为 LZW 压缩封装后，浏览器测试链未同步，npm run test:remake 立即中断

- **位置**：`remake/app.js:118`（serializeSave 改为 {version,company,saveMeta,year,month,zgcEncoding,data} 封装）+ `remake/app.js:76-97`（LZW 编解码）· 测试断言：`remake/browser-test.js:39`、`remake/operations-browser-test.js:286`
- **触发**：直接跑 `npm run test:remake`
- **实测**（主代理亲跑）：

```
PASS 连续120个月实际收支对账
PASS 月度策略名额全局唯一（经营台与宏观共享）
node.exe : AssertionError [ERR_ASSERTION]: CEO is trimmed and saved separately from company name
    at D:\zgcv2\remake\browser-test.js:39:1
EXIT=1
```

  `browser-test.js:39` 断言 `JSON.parse(localStorage.getItem('zgc_remake_slot_1')).ceoName==='林远'`，
  但新格式顶层只有 version/company/saveMeta/year/month/zgcEncoding/data，**顶层不再有 ceoName** ⇒ 断言必然失败。
  `operations-browser-test.js:286` 同理读取 `saved.operations.releaseResultQueue`，报 `Cannot read properties of undefined`。
- **影响**：
  1. `npm run test:remake` **红**，而 `release:gate` 依赖它 ⇒ 发布门禁失效；
  2. 断点之后的 **12 个测试全部从未执行**：operations-browser / npc-product-browser / content-ui-browser / v1.1-browser / talent-browser / annual-browser / office-owned-browser / office-lease-browser / layout-width-test / layout-pathology / release-safety-test / package-remake-test；
  3. 主代理手工补跑这 12 项，**其余 11 项全部 PASS**（layout-width 286 组合无溢出、layout-pathology 52 视图×2 宽度 PASS、release-safety 16 项 PASS、package-remake 16 项 PASS、6 个浏览器测试全 PASS）⇒ **代码本身没坏，是测试断言过期**。
- **LZW 编解码本身无损**（主代理实测 7 组 round-trip 全部 lossless=true，含空对象/空串/中文/emoji 代理对/控制字符）：

```
small | jsonChars=53   encodedChars=68   ratio=128.3% lossless=true
big-2030-like | jsonChars=57619 encodedChars=9795 ratio=17.0% lossless=true
empty-obj | jsonChars=2 encodedChars=4     ratio=200.0% lossless=true
emoji-surrogate | jsonChars=12 encodedChars=22 ratio=183.3% lossless=true
```

  ⇒ **压缩实现无缺陷，缺陷在测试未跟上格式变更**。
- **修复方向**：两处测试改为走真实解码路径（如 GameRemake.state() / 解码后的 slot 对象）而非直接 JSON.parse 裸 localStorage；或让 serializeSave 保留顶层 ceoName 兼容字段。

---

# P1 · 严重功能或金额错误

## A. 财务与报告层

### A-1 年度自设目标每个存档只能设定一次，结算后面板永久停在那一年的判决
- **位置**：`remake/report.js:266`（r.annualGoal={...}，全仓唯一写入点，**无归档/清空**）+ `remake/app.js:656`（表单仅在 !goal 时渲染）
- **触发**：1984 年 1 月设定 1985 年目标 → r.report.annualGoal 永久存在 → 表单分支此后永不可达
- **实测**（主代理探针）：

```
[A1] setAnnualGoal#1 {"ok":true,"message":"1985 年度目标已设定：营业收入 ¥230,000"}
[A1] 1985年2月 status= {"pending":false,"met":false,"actual":0,"progress":0}
[A1] setAnnualGoal#2(1986) {"ok":true,"message":"1986 年度目标已设定：营业收入 ¥999,999"}   ← 覆盖了 1985 的目标
[A1] 1985年12月结算后 status= {"pending":true,...}   ← 1985 的目标因被覆盖而永不结算
[A1] goal 仍存在 = true  goalYear= 1986
```

- **影响**：43 年长局里年度目标只能玩一次（奖励 ¥3,000–15,000 + 声望 3 与年度声望 -1 各只触发一次）；12 月结算后面板永久显示陈旧判决（"1985 年度自设目标 · 未达成 · 声望 -1"），玩家每年打开年报都以为刚失败。
- **附带的模型层漏洞**：setAnnualGoal **无"已有目标"拦截**，直接覆盖 r.annualGoal，旧目标连同其结算被静默丢弃（实测：1985 目标被 1986 目标顶掉后，1985年12月结算后 pending=true ⇒ 该目标永不结算、不扣声望、不发奖）。当前因 UI 无入口而不可达，**修好 A-1 后会立刻变成免罚漏洞**，两者必须一起改。
- **修复方向**：结算后把 r.annualGoal 归档进 r.annualGoals[] 并清空当前项；UI 判定改为"无**当年**目标"；setAnnualGoal 增加"已有未结算目标"拦截。

### A-2 目标年进行中（1–11 月）面板直接判「未达成 · 声望 -1」
- **位置**：`remake/report.js:269-277`（annualGoalStatus）
- **触发**：1985 年 2 月（目标年刚开始）打开年度经营总结
- **实测**：

```
[A2] 1985年2月 pending= false  met= false  actual= 0  progress= 0
```

  state.year<goal.year 为 false ⇒ pending 恒 false ⇒ UI 走 app.js:657 的"未达成 / 声望 -1"分支。
- **影响**：目标年刚开始玩家就被告知失败；若 3 月前流水已超目标则显示"已达成 · 奖励已发放"，但奖励要到 12 月才发——同一屏两套相反结论（原 P0-1 的口径分裂在目标年窗口内重现）。
- **修复方向**：annualGoalStatus 在「目标年 且 state.month!==12 且未 settled」时返回 pending:true。

### A-3 年度目标达成奖励记入下一个账期：12 月流水少算、次年 1 月多算
- **位置**：`remake/report.js:124`（settleAnnualGoal(state) 在 Cash.close(state) **之后**调用）
- **触发**：目标年 12 月达成营收目标
- **实测**：

```
[A3] settleAnnualGoal notices= ["年度目标达成！营业收入 300,000 元（达成率 130%）；获得奖励 ¥5,750、声望 +3"]
[A3] cashDelta= 5750  repDelta= 3
[A3] cashbook.pending= [{"date":"1985年12月","amount":5750,"category":"年度目标达成奖励"}]
```

  奖励落入 cashbook.pending，在**下一次 Cash.close** 才计入 ⇒ 1985 年 12 月的月结行少 5,750，次年 1 月的收入行却挂着 "1985年12月" 的日期；generateAnnual 的年度营收/净现金流同口径少算。
- **修复方向**：把 settleAnnualGoal 移到 Cash.close(state) **之前**（与同文件 settleAnnualStrategy 同位置）——注意与 A-1/A-2 一并修，避免"结算顺序回退"重新引入旧 P0-1。

## B. 市场与运营层

### B-1 收购 NPC 产品会把对方的**全部历史销量**搬进玩家产品档案 → 白拿年度评选
- **位置**：`remake/market.js:1208-1211`（acquireNpcProduct：1210 行 sales=(p.salesHistory||[]).map(...)、sold=、revenue= → 1211 行 own.sold/own.revenue/salesHistory:sales）
- **触发**：渠道页 → 收购一个已发布的 NPC 产品
- **实测**（主代理探针，构造 1984 年 3/6/9 月共 600 件销量的 NPC 产品）：

```
[B1] preview ok= true  price= 109700  revenue= 59400  inventory= 50
[B1] 收购后 own.sold= 600  own.revenue= 59400
[B1] own.salesHistory dates= ["1984年3月","1984年6月","1984年9月"]
[B1] 玩家现金变化= -109700
[B1] annualSales(own,1984)= {"sold":600,"revenue":59400,"months":3}  参与评选 eligible= true
[B1] generateAnnual playerAwards= 1  awards= [{"who":"玩家","name":"测试计算器"},...]
```

  年度评选口径 `remake/report.js:174` 按 salesHistory 的日期归年 ⇒ 玩家**分文未收**的 NPC 历史销量直接变成自己的年度荣誉（playerAwards 由 0 变 1）。
- **修复方向**：收购只转移权益与库存，sold/revenue/salesHistory 归零（或改 ownedSince 口径），历史行不参与 annualSales。

### B-2 收购产品的售价在下一个结算月被年度重定价覆盖，收购价与到手价值脱钩
- **位置**：`remake/market.js:1211`（price: Math.max(1,Number(p.lastPrice)||(item&&item.retail)||1000)，**未设 pricedYear**）vs `remake/operations.js:1430-1438`（repriceProducts）
- **实测**：

```
[C3] 收购时 price= 99  pricedYear= undefined
[C3] 结算后 price= 3800        ← ×38.4
```

- **影响**：npcProductAcquisitionPreview 给出的"收购价格"与玩家侧资产口径完全不一致，玩家无法核对这笔交易；p.lastPrice 实际从未生效。
- **修复方向**：收购时设 pricedYear: state.year 并用玩家侧同一公式算 price。

### B-3 风险分档毛利上限在 priceIndex=1 的年份完全失效
- **位置**：`remake/operations.js:72`（projectMarginCaps={'较低':2.5,'中等':3.2,'较高':4}）+ `remake/operations.js:120`（cap=Math.max(p.reward, Math.round(cost*cap/100)*100)）
- **触发**：1984 年（priceIndex=1）承接商业项目
- **实测**：

```
1984 高校机房建设   cost=32000 reward=98000 倍率=3.063  <<< 超过 2.5 档上限
1984 门店账目电子化 cost=8000  reward=32000 倍率=4.000  <<< 超过 2.5 档上限
1984 微机装机与培训 cost=12000 reward=52000 倍率=4.333  <<< 超过 2.5 档上限
1984 打字排版服务   cost=9000  reward=42000 倍率=4.667  <<< 超过 2.5 档上限
1990 微机装机与培训 cost=21700 reward=54300 倍率=2.502  <<<
1990 单机财务软件   cost=32500 reward=81300 倍率=2.502  <<<
```

  Math.max(p.reward, …) 使 cap 恒不低于原始 reward；priceIndex=1 时 raw=p.reward ⇒ 上限从不生效。**低风险档反而是全池回报最高**（4.667×），风险分档形同虚设。
- **修复方向**：cap 直接取 Math.round(cost*ratio/100)*100，不要与 p.reward 取 max。

## C. UI 层与工程发布链

### C-1 导入任意 version:1 JSON 存档凭空 +¥800,000
- **位置**：`remake/app.js:126`（parseSave：if(!v.talent)v.cash=(Number(v.cash)||0)+800000）
- **触发**：开始页 → 导入备份到此槽 → 选 {"version":1,"company":"导入测试","ceoName":"导入","cash":1000,"year":1990,"month":1}
- **实测**（主代理探针，含对照组）：

```
[B3] 导入 version:1 存档 cash= 801000  期望 1000 → 凭空 +800000
[B3] 对照 version:2 cash= 1000
```

- **影响**：删档后可重复导入，每槽一次；白拿 80 万现金（≈起始资金 100 万的 80%），直接破坏长局平衡与排行榜公平。
- **修复方向**：删掉该加钱分支；老存档缺 talent 由 hydrate 补默认值，不补资源。

### C-2 coreViews 白名单裁掉 12 个功能页面，玩家零入口（且模型层仍在往这些页面推送事件）
- **位置**：`remake/app.js:18-24`（白名单）vs `app.js:25-30`（operationMeta/marketMeta/companyMeta/talentMeta/reportMeta 元数据**全部保留**）
- **实测**（真 Chrome 1440px，逐页点击 + 全 DOM onclick 扫描）：

```
[S] primary-nav = {"count":6,"labels":["园区","业务","市场","公司","人才","报表"]}
[S] 业务 tabs(4) = ["经营台","商业项目","自研产品","历史周期"]
[S] 市场 tabs(5) = ["市场总览","产品代理","订单交付","渠道门店","产品线"]
[S] 公司 tabs(7) = ["公司总览","公司档案","资产管理","库存明细","资金管理","办公空间","银行融资"]
[S] 人才 tabs(4) = ["人才总览","候选招聘","员工档案","培训计划"]
[S] 报表 tabs(5) = ["经营复盘","经营牌照","年度总结","企业排行榜","公司编年史"]
[S] DOM onclick 中的视图跳转 = []
[S] 被裁视图中，有 DOM 入口的 = []
[S] 被裁视图中，零 DOM 入口的 = ["overseas","keyaccounts","ads","competition","governance","capital","departments","payroll","performance","decisions","monthly","awards"]
[S] 12 个页面均能渲染但标签高亮数全为 0（进得去、回不来）
```

- **模型层仍在推送这些页面**（主代理实测后果）：

```
[D1] 3 个月后 market.event = {"title":"星河电子正在渠道扩张","resolved":false,"npcId":"xinghe","action":"growth"}
[D1] 再 3 个月后 event = {"title":"星河电子正在渠道扩张","resolved":false}   ← 永久挂起
[D2] keyAccountHistory 末条 = {"result":"已过期","reason":"报价窗口关闭","plan":"未报价"}
```

  `market.js:921` 每 3 个月生成竞争事件（resolved:false，唯一响应按钮在不可达的竞争态势页 app.js:433）；
  `market.js:964` 每 3 个月生成大客户商机、窗口 2 个月（market.js:968）⇒ **每个商机必然过期，季度营收机会 100% 流失**。
- **影响**：海外市场/大客户报价/广告投放/竞争态势/权限审批/资本中心/部门与工位/薪资预览/绩效评估/决策日志/月结账目/年度荣誉——玩家永久无法访问；README 仍在宣传"资本市场/海外市场/广告渠道/大客户"。
- **修复方向**：为这些页面补二级入口，或连同模型层结算一起下线（**必须同批**，否则只修一半更糟）。

### C-3 12 月月结预览漏算次年 1 月牌照年检费
- **位置**：`remake/app.js:1527`（fixed 汇总无 license annual 项）+ `app.js:1592`（state.month++ 后才调 ReportGame.settleLicenses）+ `remake/report.js:87`（settleLicenses 仅在 state.month!==1 时提前 return，即只在 1 月扣款）
- **实测**（真 Chrome，持"软件经营许可" annual ¥5,000，同存档同口径仅改月份）：

```
[L2] 11月 预览 cashAfter= 919180  实结 cash= 919180  delta= 0        ← 其余项精确
[L2] 12月 预览 cashAfter= 914560  实结 cash= 909560  delta= 5000    ← 漏算年费
[L2] 12月实结行 = {"label":"1989年12月","income":0,"expense":4620,"net":-4620,"closing":914560}
```

- **影响**：预览"预计结算后现金"比真实到手高 ¥5,000/牌照；玩家按预览拍板现金安全线，1 月实际击穿。
- **修复方向**：fixed 汇总补 nextMonth===1 时的牌照年检费。

### C-4 16 个已跟踪文件依赖**未入库**的 remake/chrome-path.cjs
- **位置**：`remake/chrome-path.cjs`（git ls-files 无输出 = 未跟踪）
- **实测**（主代理核实）：

```
$ git ls-files remake/chrome-path.cjs
(空)
依赖它的已跟踪文件（16 个）：layout-width-test.js / package-remake-test.mjs /
remake/{annual-browser-test,browser-test,office-lease-browser-test,office-owned-browser-test,
       operations-browser-test,r11-lowend-probe,release-safety-test,talent-browser-test}.js /
tools/{gameplay-loop-audit,layout-pathology,legibility-floor,playtest-eval,ui-probe,ui-sweep}.mjs
```

- **影响**：干净克隆 / CI 上跑 npm run test:remake 或 release:gate ⇒ 整个浏览器测试链与发布闸门 MODULE_NOT_FOUND 全挂。
- **修复方向**：git add remake/chrome-path.cjs。

## D. 系统 / 资产 / 人才层

### D-1 只读预览函数会改写存档（铁律 3 被打破）
- **位置**：`remake/talent.js:47`（repairEmployeeIds）+ `remake/talent.js:71`（ensure() 末尾调用）+ `remake/estate.js:252`（repairBranchIds）+ `remake/estate.js:287`（ensure() 调用）
- **实测**（主代理探针）：

```
[F2] 预览后 员工ID= [ 'E01', 'E02' ]        ← 调用前是 ['E01','E01']
[F2] 预览改写存档 = true
[E1] branchPreview 后 分部ID= [ 'BR-1', 'BR-2' ]   ← 调用前是 ['BR-1','BR-1']
[E1] branchPreview 后 改写= true
```

  即：**玩家只是打开加薪预览 / 绩效预览 / 分部评估面板，就静默重命名 ID、重挂 training/development/performanceHistory.employeeId、重写 operations.project.teamAllocation 键与 teamLeader**。
- **影响**：UI 缓存的 talentSelected（旧 ID）失效 ⇒ 员工档案面板跳到另一人；培训/绩效记录被挂到"第一个同号员工"身上。健康存档下无影响（重号存档才有），但玩家无法预期"看面板"会改数据。
- **修复方向**：把两个 repair 从 ensure() 里移出，只在 parseSave/读档迁移入口调用一次；ensure() 保持纯读。

---

# P2 · 局部体验与一致性

- **P2-1 tab 栅格列数与实际 tab 数错配**（实测 1440px）：市场 5 tab / **9 列**（右侧空白 **532px**）、人才 4 / **7**（**513px**）、公司 7 / 9（270px）、报表 5 / 6（204px）、业务 4 / 4 ✅。company.css 有 7/8/9 三条 .company-tabs 定义、后者覆盖 ⇒ 改第一条无效。
- **P2-2 进入被裁页面后标签栏无高亮、无法用标签栏返回**：12 个页面实测 active 计数全为 0；active 判断仍用 opsView/marketPage/companyPage/talentPage，但标签集合已裁。
- **P2-3 report.annual 无上限**（`report.js:217` 无 slice，对比 `report.js:122` 的 r.months.slice(0,60)）：实测 43 年后 43 条、36,470 字符。配合三槽存档是潜在膨胀点，但当前体量可控。
- **P2-4 zoneEffects 取各区最大值而非累加**（`estate.js:342`）：实测解锁 west+east+south+north ⇒ customer 仅 1.32（累加应为 +1.65 量级）；逐区弹窗显示值与实际一致，**不构成账目错误**，但收益口径需在 UI 标明。
- **P2-5 托管"月度重点自动执行"在玩家从未手动选过时恒失效且静默**（`system.js:227` fallback 'sales'）：实测 3 个月 lastFocusPeriod 恒为 ''、focus 从未设置、零执行零通知。
- **P2-6 绩效淘汰机制已下线但文案仍承诺**（`talent.js:395` 空实现 vs `app.js:604` "连续 2 个月评级 C，公司将解除劳动合同"）：实测 C 级连续 2 个月后无任何后果。
- **P2-7 "守土有责" ¥6,000 成就不可领取**：判定读 s.talent.history（`system.js:29`），但加薪挽留只写 employee.history 与 report.chronicle（`talent.js:150`）。实测加薪挽留成功后 complete:false。
- **P2-8 打包器静默丢弃新增 script/link**（`tools/bundle-remake.mjs:31` sourcesOf 只认 data-sources + `:90` rewrite 删掉全部原标签）。实测（TEMP 隔离副本，未碰仓库）：

  ```
  BEFORE html mentions newfeature: True / newstyle: True
  REMAKE BUNDLE PASS · 21 个样式表 → bundle.css · 13 个脚本 → bundle.js
  AFTER  html mentions newfeature: False / newstyle: False
  AFTER  data-sources contains new: False
  AFTER  bundle.js contains __NEW__: False / bundle.css contains .newfeature: False
  AFTER  newfeature.js still on disk but unreferenced: True
  ```

  新增功能/样式在发布版**彻底消失**，构建却打印 PASS，文件留在磁盘零引用 ⇒ 下一个人会误以为已上线。
- **P2-9 .gitignore 未覆盖大体积目录**：git check-ignore 全部 NO —— _incoming/（25,856 文件 / 7,067 MB）、godot/（2,749 文件 / 657 MB）、release/（66.7 MB）、qa-play-20261119/（12.7 MB）、design/。一次 git add -A 会把 ~7.8 GB 无关文件入库。
- **P2-10 package-remake-test.mjs 硬依赖外部 unzip**（:137,:148 execFileSync('unzip',...)），而打包脚本本身用 System32\tar.exe。本机恰好有 unzip 故不触发，干净 Windows/CI 会 ENOENT。
- **P2-11 客户集中度折扣文案与代码不一致**：`operations.js:113` CONCENTRATION_DISCOUNT=.75，但 `:111` 注释与 `:120` 文案都写 "报价 ×0.85" ⇒ 玩家按文案高估 10 个百分点。
- **P2-12 dealerYearly 写而不读**：全仓仅 market.js 4 处写入、report.js:183-188 的年度经销商排名读的是 channelHistory/dealerFailures ⇒ 年度履约档案（含 annual.breach）无人消费，只增不减。

---

- **P2-13 存档写入未捕获 QuotaExceededError，配额溢出时静默丢档**：
  `remake/app.js:131` 的 `writeSlot` 直接 `localStorage.setItem`，**无 try/catch**。
  实测（真 Chrome，灌满 localStorage 后再写一个 1,076,557 字符的槽）：

  ```
  [Q2] 填满后 = {"junkWritten":19,"usedChars":4985928,"usedMB":"4.75"}
  [Q2] 满载后再写 1,076,557 字符的槽 = {"thrown":"QuotaExceededError: Failed to execute 'setItem' on 'Storage': Setting the value of 'zgc_remake_slot_9' exceeded the quota.","slotLen":0}
  [Q2] 运行时异常数 = 0
  ```

  ⇒ 异常直接向上抛、**不弹提示、槽位写入 0 字符**，玩家以为存上了（上一槽内容仍在，不会丢旧档，但新进度全丢）。
  当前三槽容量已够（见复核表 P0-3），故降为 P2；但一旦玩家占用其他 localStorage 键（浏览器插件、其它同源应用）就会踩到。
  **修复方向**：writeSlot 捕获 QuotaExceededError → toast 明确提示"存档空间不足，本次进度未保存"并返回 false（不要让上层误以为已保存）。

# 上一轮结论复核表

| 上一轮条目 | 状态 | 证据 |
|---|---|---|
| **P0-1 年度目标漏算 12 月** | ✅ 已修 | report.js:124 改为 Cash.close 之后结算；实测 actual=240000 met=true settled=true，UI 与结算一致 |
| **P0-2 分部 ID 重号** | ✅ 已修 | 实测：开 BR-1 → 关 BR-1 → 再开得 **BR-2**（非重号）；closeBranch 改为按对象引用删除；旧档 ['BR-2','BR-2'] 经 ensure() 修复为 ['BR-2','BR-3'] |
| **P0-3 长局存档撑爆 localStorage** | ✅ 已修 | 存档改 LZW 压缩（无损，2030 长局 JSON 1,962,452 → 实存 1,076,557 字符，压缩率 55%）。主代理实测 Chrome 真实 localStorage 上限为 **4,985,928 字符**（非旧报告假设的 2.62M UTF-16 字符），三槽合计 **3,229,671 字符在配额内** ⇒ **旧 P0-3 已根治**（旧报告的配额换算有误） |
| P1-1 coreViews 裁导航 | ❌ 未修 | 实测 12 个页面零 DOM 入口 |
| P1-2 部门与工位不可达 | ⚠️ 部分修 | 页面仍不可达；但办公空间页可增/减工位 ⇒ 招聘死锁可解，降级 |
| P1-3 模型层推送玩家没见过的页面 | ❌ 未修（更广） | 实测竞争事件永久挂起 + 大客户商机 100% 过期 |
| P1-4 月结预览漏算年 1 月牌照年费 | ❌ 未修 | 实测 12 月 delta=5000 |
| P1-5 导入 version:1 存档 +800,000 | ❌ 未修 | 实测 801000 vs 对照 1000 |
| C1 chrome-path.cjs 未入库 | ❌ 未修 | 16 个已跟踪文件依赖 |
| C2 .gitignore 缺口 | ❌ 未修 | 5 个大目录未忽略 |
| P2 playerCopy 改写玩家公司名 | ✅ 已修 | 本轮实测顶栏与工作区均显示 "AI新时代科技"，state.company 一致，未见"人工智能"改写 |
| P2 tab 栅格列数错配 | ❌ 未修 | 实测空白 532/513/270/204px |

---

# 已验证无问题（专门测过，不必再查）

1. **账必平**：516 个月连跑，opening+net-closing 误差 **0 次**、"未分类变动" **0 笔**；24 条策略长局探针内置断言全部通过；4 个模块各自独立验证一致。
2. **无随机污染**：8 个生产文件内 Math.random/Date.now/performance.now **0 处**。
3. **类别必填**：全仓 **156 处** Cash.change 调用逐一解析，全部传字符串类别，无带默认值的口径参数。
4. **LZW 编解码无损**：7 组 round-trip 全 lossless=true（含空/中文/emoji/控制字符）。
5. **旧档安全降级**：7 种残缺存档跑 14 月结算 + 全部新增导出函数，无异常。
6. **长局护栏**：long-run-balance-test.js 516 ⇒ 存活路线 **14/24**、领先对手 **2.89×**（阈值 ≥8 / ≤10×）、阶段目标链 17 项全通。
7. **XSS**：safe() 全覆盖，未发现可执行注入点。
8. **打包产物一致**：bundle --check PASS（21 样式表 → bundle.css · 13 脚本 → bundle.js）；?v= 与实际 sha256 前 10 位一致；.gz 与重新 gzip 结果字节相同。
9. **租户年代过滤修复有效**：1984 年挂牌 12 次抽样只出"华北电子体验店"，不再出现 2020 年代租户。
10. **股权激励 1999 闸门**生效，旧 equityPreview/grantEquity 被同名新定义覆盖且未导出。

---

# 修复优先级建议

1. **P0-1 立刻**：两处测试断言改走真实解码路径 ⇒ 恢复发布门禁（12 个测试目前是"未执行"状态，不是"通过"状态）。
2. **P1 财务**：A-1 + A-2 + A-3 一并修（三者共用 annualGoalStatus/settleAnnualGoal，改一处必改三处，注意别把旧 P0-1 的 12 月漏算改回来）。
3. **P1 金额**：B-1 收购搬运历史销量、B-2 收购定价脱钩、B-3 风险上限失效、C-1 导入白拿 80 万。
4. **P1 可达性**：C-2 必须"补入口"与"停推送"同批做，否则修一半更糟。
5. **P1 一致性**：C-3 预览补年费、D-1 repair 移出 ensure()。
6. **P1 工程链**：C-4 git add remake/chrome-path.cjs（一行，收益最大）。
7. **P2 批量**：tab 栅格按实际 tab 数改写、report.annual 加 slice、zoneEffects 口径标注、成就判定改读 employee.history、打包器遇到新标签直接 throw、gitignore 补 5 个目录。

> **铁律提醒**：改源码后必须 node tools/bundle-remake.mjs → npm run test:remake。任何数值机制改动都要跑 long-run-balance-test 确认存活路线 ≥2、领先 ≤8×。未被击穿的存档不足都是假阴性——负结论必须穷举所有寻址/调用方式后再下。