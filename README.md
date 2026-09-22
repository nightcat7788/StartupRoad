# 中关村启示录 2 · 重制版

`Silicon Alley` 重制项目。HTML 单文件 + 模块化脚本目录，支持从 1984 年中关村创业到 2026 年的完整企业经营模拟。

## 状态（2026-09-22 凌晨）

- **P1 / P2 / P3 自研模块三方案全部落地**，长局护栏 4/23 存活 · 领先 2.23×（≥2 / ≤8× 达标）
- **全链回归** `npm run test:remake` EXIT=0（19 脚本 · 约 2.5 分钟）
- 死代码清理完毕（采购中心 / 生产基地 UI 已下线）
- 真实数据校准至 2026-09-22，国家统计局公开口径

## 快速开始

```bash
# 启动游戏（直接打开 remake/index.html 或用任意 HTTP server）
open remake/index.html

# 跑全链回归
npm run test:remake

# 单项测试
node remake/operations-test.js          # 模型层（17 子模块）
node remake/long-run-balance-test.js    # 长局护栏（43 年 × 23 策略）
node remake/operations-browser-test.js  # 浏览器测（43 子视图 · 26ms 切换）
node layout-width-test.js               # 11 宽度 × 6 页面无溢出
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
1. `node tools/bundle-remake.mjs` — 重新合并 `bundle.css` / `bundle.js`
2. `npm run test:remake` — 全链回归（19 脚本）

### 长局护栏
- `long-run-balance-test` ≥2 存活路线、领先对手资产倍数 ≤8×
- 当前 **4/23 存活 · 2.23× 领先**
- 任何数值/机制改动后必须跑长局，确认护栏未击穿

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
- 自研三方案（P1 续作/移植、P2 维度点数、P3 模拟技术授权）回归已整合进 `remake/operations-test.js`（摘要行含 `research sequel-port(P1) / research dimensional-weights(P2) / research simulated-license(P3)`）

## 版本

- 知识截止：2026-09-22
- 工程基线：`bundle.js` sha256 与 12 脚本拼接后 sha 一致（`tools/bundle-remake.mjs --check`）
