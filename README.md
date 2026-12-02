# 中关村启示录 2 · 重制版

`Silicon Alley` 重制项目。HTML 单文件 + 模块化脚本目录，支持从 1984 年中关村创业到 2026 年的完整企业经营模拟。

## 状态（2026-12-01）

- **长局护栏 14/24 存活 · 领先对手 2.34×**（≥8 存活 / ≤10× 达标），四阶段 17 项目标链全部走完
- **全链回归** `npm run test:remake` EXIT=0（63 步 · 约 4.5 分钟）；`npm run release:gate` EXIT=0
- 内容层已闭环：世界事件 106 条覆盖 43 年、牌照 13 / NPC 企业 18 / 商业项目 63 / 广告渠道 15 / 成就 23
- 自研产品五轨化 + 生态配套（synced/ahead/delayed/obsolete/pending 五档需求系数）
- **音效系统**：Web Audio 程序化合成 14 个音效，零音频素材
- **主动收官**：报表页可结束当前局生成生涯总结；2027 之后无终点，收官与否由玩家决定
- **资本市场**：回购 / 增发 / 路演 / 大股东减持 / 私有化退市 / 敌意收购防御
- 素材 16MB；43 年长局存档 LZW 压缩 + 内容校验；零随机泄漏、零 TODO
- 真实数据校准至 2026-09-25，国家统计局公开口径
- **2026-12-01 质量轮**：三轮深度审查（`CODE-REVIEW-2026-11-30.md`）P0/P1 全清，测试链假通过根除，每条修复带变异验证

### 尚未完成

- **真机验收（R11）**：需 5K Retina 真机 + 移动端 Safari / 微信内置浏览器人工跑，无法自动化。
  音效听感也必须真机判断——自动化只能证明"有波形、不削波"。
- 架构债（已评估、非阻断）：13 组模块互引靠 `window.X` 晚绑定维系（共 14 个源脚本合并为 `bundle.js`）；`app.js` 与 `operations.js` 各约 1700 行合并热点。

## 快速开始

```bash
# 启动游戏（直接打开 remake/index.html 或用任意 HTTP server）
open remake/index.html

# 跑全链回归
npm run test:remake

# 发布闸门（回归 + 43 年长局体检 + UI 全子视图双分辨率巡检）
npm run release:gate

# 单项测试
node remake/operations-test.js          # 模型层（17 子模块）
node remake/long-run-balance-test.js    # 长局护栏（43 年 × 24 策略；基线 14/24 存活、领先 ≤10×）
node remake/operations-browser-test.js  # 浏览器测（全子视图切换）
node remake/navigation-browser-test.js  # 导航可达性（23 tab / 9 内嵌模块 / 页内按钮 / 下线视图无入口）
node remake/save-codec-test.js          # 存档编解码（往返无损 / 内容校验 / 旧档兼容）
node remake/origin-passive-test.js      # 出身被动接线（海外×1.15 / 立项9折 / 大客户+6）
node remake/estate-p2-test.js           # 地产月结（甩卖报价 / 冠名罚金 / 分部时序 / 租入流水）
node layout-width-test.js               # 11 宽度 × 6 页面无溢出
node tools/layout-pathology.mjs         # 全视图 × 2 宽度：竖排文本 / 控件被撑大 / 不可滚动裁切
node tools/export-integrity-check.mjs   # 导出完整性（运行时无 undefined / 调用点全有导出）
```

## 文档索引

### 设计文档
- `remake/RESEARCH-MODULE-DESIGN.md` — 自研产品三大方案（P1 续作/移植、P2 维度点数、P3 模拟技术授权），含 §6 落地优先级 + §8 进度表
- `remake/WORLD-BIBLE-2026-09-20.md` — 世界层权威（年代错位、价格序列、宏观事件口径）
- `remake/CORE-LOOP-2026-09-20.md` — 核心循环设计（外松内紧、月度自动化、季度/年度决策）
- `remake/RISK-AND-FAILURE-2026-09-20.md` — 风险与失败路径
- `remake/GAMEPLAY-DESIGN-REVIEW-2026-09-20.md` — 玩法评测结论（最优解、租金庄家、评分口径）

### 复盘与审计
- `overview.md` — P2 #16/#17 年代错位修复轮交付总览（自研/地产 43 年跑满）
- `remake/GAMEPLAY-REVIEW-2026-09-22.md` — 玩法评测（长局 AI 测试玩家最优解、租金隐形庄家、护栏分裂）
- `remake/OPTIMIZATION-2026-09-20.md` — 优化记录
- `remake/AUDIT-2026-09-16.md` — 早期审计
- `remake/COMMERCIAL-READINESS-2026-09-18.md` — 商业化就绪评估

### 治理
- `remake/RELEASE.md` — 发布说明（本地数据、归档、隐私）
- `remake/README.md` — 重制版内部说明（开发流程、数据校准、安全线）
- `remake/CODE-REVIEW-2026-09-21.md` — 代码评审
- `remake/GAMEPLAY-FIXES-2026-09-16.md` — 历史修复清单

## 工程约定

### 改源代码后必做
1. `node tools/bundle-remake.mjs` — 重新合并 `bundle.css` / `bundle.js`（21 CSS + 14 JS）
   改 CSS 时顺序是 `tools/legibility-floor.mjs` → `bundle-remake.mjs` → 全链
2. `node tools/export-integrity-check.mjs` — 导出完整性（秒级；抓未导出/未定义的导出与调用点）
3. `npm run test:remake` — 全链回归（63 步）。**别用 `| tail` 接管道**（会掩盖退出码），重定向到文件再 `echo EXIT=$?`

### 长局护栏
- `long-run-balance-test` ≥8 存活路线、领先对手资产倍数 ≤10×
- 当前 **14/24 存活 · 2.34× 领先**（2026-12-01；领先倍数由 market.js 的「NPC 资本追赶」机制压低，属设计）
- 任何数值/机制改动后必须跑长局，确认护栏未击穿
- 档位扫描很便宜（单跑约 1.4 秒）：改常量 → 跑 → 还原，勿凭感觉定参

### 测试与工具铁律（2026-12-01 质量轮新增）
- **浏览器测试统一用 `remake/cdp-client.cjs`**：`connect()` 建连、`done(client,'… PASS')` 收尾、`cleanupProfile(profile)` 清理。
  禁止手写内联 CDP 客户端——旧写法在 Chrome 中途死亡时零断言却报 PASS（退出码 0）。
  退出守卫在**首次 `connect()` 时启用**：没调 `done()` 的测试 EXIT=1。只用 `cleanupProfile` 的巡检脚本不调 `connect`，不受影响
- **新增 UI 动作必须补「点按钮 → 断言状态与存档」的测试**；巡检工具必须同时收集 `console.error`
  （玩家动作经 `runAction` 吞异常，不触发 `Runtime.exceptionThrown`）
- **每条 bug 修复都要做变异验证**：撤掉修复 → 对应测试必须变红，否则测试是空的
- **营业收入口径唯一来源 `Cash.rowOperating(month)`**：贷款/融资/卖楼不计入；新增非经营流入类别须登记
  `GameCash.NON_OPERATING_INFLOW`（report-test 有完备性断言）

### 新增函数前先 grep 同名（app.js 专项）
- 函数声明**后者胜出**；多个 `Object.assign(window.GameRemake,…)` 块之间同名键会互相覆盖
- 曾因新增 `reviewRetire` 撞上"产品退市"同名函数，两边一起坏（按钮无反应且静默）

### 网格容器的直接子项陷阱（CSS 专项）
- 文本节点 / `<em>` / `<small>` 作为 grid 容器直接子项，会被自动排进**首列**（常是 18px 图标列）→ 竖排单字
- 卡片类元素别忘了 `grid-column:1/-1`，否则被挤进窄列
- 全局 `min-height:44px` 触控规则会泄漏进复选框 → 小控件显式 `min-height:0`
- 这三类不报错、页面不溢出、UI 巡检也全绿，只有人眼能发现 → 由 `tools/layout-pathology.mjs` 量化守住

### 硬守护
- `cash.js` 非有限数直接 throw，每回合 `opening + net - closing < .01`，账必平
- `talent.js` 工资挂 `nationalAnnualWage`，欠薪→士气→离职闭环完整
- 生产源码 0 处 `Math.random` / `Date.now` / `performance.now`（随机性走 `rng.js` 的稳定型 seeded 随机）

## 数据口径

- **真实数据**：1984 年因全国 CPI 序列口径不足，采用当年商品零售价格涨幅；2026 年采用截至 8 月的阶段数据；其余年度按国家统计局公开序列校准。
- **模拟内容**：采购折算、市场需求、NPC 企业、商品价格、订单与经营结果均为游戏参数，不代表真实企业数据。
- **UI 合规措辞**：所有玩法页标注"经营情景值"、"非真实企业专利/IP"等，避免玩家误以为真实数据。

## 私有护栏（工作流内部）

- `.workbuddy/memory/` —— 项目每日工作日志 + 长期 MEMORY.md（蒸馏后的项目关键事实）
- 自研回归已整合进 `remake/operations-test.js`（摘要行含 `research sequel-port(P1) / research dimensional-weights(P2) / research simulated-license(P3) / three-track profiles / software version maintenance(P3-1) / hardware tooling cert(P3-3)`）
- 自研已由三轨扩为五轨（software / hardware-pc / hardware-game / game-pc / game-gameconsole），老存档经 `LEGACY_TYPE` 迁移；`productLifecycle.track` 对外仍保持老 key，成就与榜单依赖它识别赛道

## 版本

- 知识截止：2026-09-25
- 工程基线：`bundle.js` sha256 与 13 脚本拼接后 sha 一致（`tools/bundle-remake.mjs --check`）
- 游戏时间轴：1984 年 1 月 — 2026 年 12 月为史实年代；跨过 2026 仅打里程碑，游戏继续（沙盒）
