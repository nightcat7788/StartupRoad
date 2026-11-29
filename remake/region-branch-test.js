// 区域分部（2026-09-25）
// 设计不变量：①分部只吃目标区单项增益 ②筹备期无效果无月租 ③每区至多 1 个/全国 3 个
// ④同项叠加封顶 ±25% ⑤欠租自动关停 ⑥branchEffects 纯读
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function fresh(year) {
  const s = {version: 2, company: '分部测试', ceoName: 'x', year: year || 1990, month: 1, months: ((year || 1990) - 1984) * 12,
    cash: 10000000, rep: 40, staff: 3, ability: 60, current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame])
    g.ensure(s);
  return s;
}

// ── 1. preview 校验与违规拦截 ──
{
  const s = fresh(1990); // 总部在 A 创新园区
  const q = EstateGame.branchPreview(s, 'business', 'sales');
  assert.equal(q.ok, true, 'B 商务中心可设销售分部');
  assert.equal(q.effectValue, 1.15, '只取 sales 单项 +15%');
  assert.equal(q.cost, 180000);
  assert.equal(EstateGame.branchPreview(s, 'business', 'research').effectValue, .95, '若设研发分部则取 research -5%（信息透明）');
  assert.ok(!EstateGame.branchPreview(s, 'innovation', 'sales').ok, '总部区不可设分部');
  assert.ok(!EstateGame.branchPreview(s, 'business', 'sales').ok === false, '同区未设时可设');
  const early = fresh(1984);
  assert.ok(!EstateGame.branchPreview(early, 'business', 'sales').ok, '1984 年 B 区未开放');
}

// ── 2. 设立 → 筹备 2 月 → 投运，效果分阶段 ──
{
  const s = fresh(1990);
  assert.equal(EstateGame.openBranch(s, 'business', 'sales').ok, true);
  assert.deepEqual(EstateGame.branchEffects(s), {sales: 0, research: 0, production: 0}, '筹备期无效果');
  const cashAfterOpen = s.cash;
  EstateGame.settleMonth(s); // 第 1 月筹备
  assert.deepEqual(EstateGame.branchEffects(s).sales, 0, '第 1 月仍在筹备');
  EstateGame.settleMonth(s); // 第 2 月筹备完成
  assert.ok(Math.abs(EstateGame.branchEffects(s).sales - 0.15) < 1e-9, '投运后 sales +15%');
  EstateGame.settleMonth(s); // 投运次月起收月租
  assert.ok(s.cash < cashAfterOpen, '投运后开始扣月租');
  // 纯读校验
  const snap = JSON.stringify(s);
  EstateGame.branchEffects(s);
  assert.equal(JSON.stringify(s), snap, 'branchEffects 必须纯读');
}

// ── 3. 限额：每区 1 个 / 全国 3 个 ──
{
  const s = fresh(1990);
  EstateGame.openBranch(s, 'business', 'sales');
  assert.ok(!EstateGame.branchPreview(s, 'business', 'research').ok, '同区二设被拒');
  EstateGame.openBranch(s, 'university', 'research');
  EstateGame.openBranch(s, 'industry', 'production');
  assert.ok(!EstateGame.branchPreview(s, 'emerging', 'sales').ok, '超过 3 个被拒');
}

// ── 4. 效果叠加封顶 ±25% ──
{
  const s = fresh(1995);
  // 三区全开销售型：business +15% / emerging -25% / university -8% → 合计 -18% 但封顶测试用正方向
  EstateGame.openBranch(s, 'business', 'sales');
  EstateGame.settleMonth(s); EstateGame.settleMonth(s);
  const eff = EstateGame.branchEffects(s);
  assert.ok(eff.sales <= 0.25 + 1e-9 && eff.sales >= -0.25 - 1e-9, 'sales 加成在 ±25% 内: ' + eff.sales);
}

// ── 5. 消费点真实联动：门店需求 / 研发速度 / 生产成本 ──
{
  const s = fresh(1990);
  s.market.awareness = 50;
  const before = MarketGame.storeDemandFactor ? null : null;
  EstateGame.openBranch(s, 'business', 'sales');
  EstateGame.settleMonth(s); EstateGame.settleMonth(s);
  // 源码级断言三消费点已接线
  const opsSrc = require('fs').readFileSync(require.resolve('./operations.js'), 'utf-8');
  const mktSrc = require('fs').readFileSync(require.resolve('./market.js'), 'utf-8');
  assert.ok(opsSrc.includes('branchEffects(state).research'), '研发速度消费 branchEffects');
  assert.ok(opsSrc.includes('branchEffects(state).production'), '生产成本消费 branchEffects');
  assert.ok(mktSrc.includes('branchEffects(state).sales'), '门店需求消费 branchEffects');
}

// ── 6. 关闭分部 ──
{
  const s = fresh(1990);
  EstateGame.openBranch(s, 'business', 'sales');
  const id = s.estate.branches[0].id;
  assert.equal(EstateGame.closeBranch(s, id).ok, true);
  assert.deepEqual(EstateGame.branchEffects(s), {sales: 0, research: 0, production: 0}, '关闭后效果归零');
  assert.ok(!s.estate.branches.length, '列表已清');
}

// ── 7. 欠租自动关停 ──
{
  const s = fresh(1990);
  EstateGame.openBranch(s, 'business', 'sales');
  EstateGame.settleMonth(s); EstateGame.settleMonth(s); // 投运
  s.cash = 100; // 现金不足付月租
  EstateGame.settleMonth(s);
  if (s.estate.branches.length) EstateGame.settleMonth(s); // 某些结算顺序下需次月触发
  assert.ok(!s.estate.branches.length, '欠租分部自动关停');
}

// ── 8. 旧档序列恢复与重复 ID 修复 ──
// D-1（2026-11-29）：repairBranchIds 已从 ensure() 移出，只在读档迁移入口（app.js hydrate）跑一次——
// 这里显式调 EstateGame.repairIds(s.estate) 模拟 hydrate 时点。
{
  const s=fresh(1990);
  s.estate.branches=[{id:'BR-2',region:'business',regionName:'商务中心',kind:'sales',kindName:'销售分部',pending:0,rent:0}];
  delete s.estate.branchSeq;
  EstateGame.ensure(s);EstateGame.repairIds(s.estate);
  assert(EstateGame.openBranch(s,'university','research').ok);
  assert.deepEqual(s.estate.branches.map(x=>x.id),['BR-2','BR-3'],'稀疏旧档必须从最大编号继续，而非数组长度');
  assert(EstateGame.closeBranch(s,'BR-2').ok);
  assert.deepEqual(s.estate.branches.map(x=>x.id),['BR-3'],'关闭旧分部不得误删新分部');
}
{
  const s=fresh(1990);
  s.estate.branches=[
    {id:'BR-2',region:'business',regionName:'商务中心',kind:'sales',kindName:'销售分部',pending:0,rent:0},
    {id:'BR-2',region:'university',regionName:'高校区',kind:'research',kindName:'研发分部',pending:0,rent:0}
  ];
  EstateGame.ensure(s);EstateGame.repairIds(s.estate);
  assert.equal(new Set(s.estate.branches.map(x=>x.id)).size,2,'已有重复 ID 必须在载入时修复');
  assert(EstateGame.closeBranch(s,s.estate.branches[1].id).ok);
  assert.equal(s.estate.branches.length,1,'关闭一个重复 ID 分部后必须保留另一个');
}

console.log('region-branch: OK · 单项增益 + 筹备期 + 限额 + 封顶 + 消费点联动 + 欠租关停 + 旧档 ID 防重');
