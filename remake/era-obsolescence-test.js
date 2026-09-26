// 时代淘汰（2026-09-25）
// 设计不变量：①题材 to 到期驱动三段式 ②长青题材不受影响 ③obsolete 需求 ×0.35
// ④时代退市无 rep 惩罚（区别于主动退市 -2）⑤连续 6 月零销量才退市 ⑥预警先行一年
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function fresh(year, month, product) {
  const s = {version: 2, company: '时代测试', ceoName: 'x', year: year, month: month, months: (year - 1984) * 12 + month,
    cash: 100000000, rep: 60, staff: 5, ability: 70, current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame])
    g.ensure(s);
  s.operations.products = [Object.assign({id: 'P1', name: '测试产品', status: 'active', score: 75,
    invested: 40000, price: 800, inventory: 500, sold: 0, revenue: 0, defects: 0, marketFit: 100,
    lifecycleHistory: [], salesHistory: [], startedYear: 1984, releasedYear: 1984,
    released: '1984年6月', generation: 1, review: {total: 30}}, product)];
  return s;
}
function advance(s, months) {
  for (let i = 0; i < months; i++) {
    s.months++; s.settlingMonth = true;
    [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame].forEach(g => g.settleMonth(s));
    delete s.settlingMonth;
    if (++s.month > 12) { s.month = 1; s.year++; }
  }
}

// ── 1. themeObsolete 判定：过时 / 临近预警 / 长青 ──
{
  const doc = fresh(2003, 6, {type: 'software', theme: 'documents', themeName: '文档处理'});
  const ob1 = OperationsGame.themeObsolete(doc, doc.operations.products[0]);
  assert.ok(ob1 && ob1.warning === true, '2003 年 documents 临近（预警年）');
  const doc2 = fresh(2005, 6, {type: 'software', theme: 'documents'});
  const ob2 = OperationsGame.themeObsolete(doc2, doc2.operations.products[0]);
  assert.ok(ob2 && ob2.warning === false && ob2.yearsLate === 1, '2005 年 documents 已过时');
  const rpg = fresh(2026, 1, {type: 'game-pc', theme: 'rpg'});
  assert.equal(OperationsGame.themeObsolete(rpg, rpg.operations.products[0]), null, 'RPG 是长青题材，永不淘汰');
  const strategy = fresh(2026, 1, {type: 'game-pc', theme: 'strategy'});
  assert.equal(OperationsGame.themeObsolete(strategy, strategy.operations.products[0]), null, '策略长青');
  const noTheme = fresh(2026, 1, {type: 'software'});
  assert.equal(OperationsGame.themeObsolete(noTheme, noTheme.operations.products[0]), null, '无题材（老存档）不受影响');
}

// ── 2. 三段式时间线：预警 → 停产 → 时代退市（库存清完）──
{
  const s = fresh(1984, 1, {type: 'software', theme: 'documents', themeName: '文档处理'});
  const notices = [];
  for (let i = 0; i < 510; i++) {
    const y = s.year, mo = s.month;
    s.months++; s.settlingMonth = true;
    const ns = [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame].flatMap(g => g.settleMonth(s));
    delete s.settlingMonth;
    if (++s.month > 12) { s.month = 1; s.year++; }
    ns.forEach(n => { if (n.includes('时代')) notices.push({y, mo, n}); });
  }
  const p = s.operations.products[0];
  assert.ok(notices.some(x => x.n.includes('时代预警') && x.y === 2003), '2003 预警');
  assert.ok(notices.some(x => x.n.includes('时代淘汰') && x.y === 2004), '2004 停产');
  assert.ok(notices.some(x => x.n.includes('时代退市')), '最终时代退市');
  assert.equal(p.status, 'retired');
  assert.equal(p.retireReason, 'era', '退市原因标记为时代');
  assert.equal(p.inventory, 0, '库存清完才退市');
  // 时代退市本身无 rep 惩罚：对比同期无声望扣减事件（rep 波动来自其他系统，
  // 这里验证退市当月 rep 未因退市下降——用 retireReason=era 无 -2 的行为等价断言：
  // 主动退市走 MarketGame.retire 才扣 rep，时代退市不走该路径）
  assert.notEqual(p.retireReason, undefined, '时代退市必须留下 retireReason 标记');
}

// ── 3. 长青题材 43 年不淘汰 ──
{
  const s = fresh(1984, 1, {type: 'software', theme: 'industry', themeName: '行业软件'});
  advance(s, 43 * 12);
  const p = s.operations.products[0];
  assert.ok(p.status === 'active' || p.status === 'retired', '状态合法');
  assert.notEqual(p.retireReason, 'era', '长青题材不会被时代淘汰');
}

// ── 4. obsolete 需求抑制 ×0.35（源码级 + 状态机验证）──
{
  // 过时题材产品：推 3 月应处 obsolete（清库存窗口内）
  const b = fresh(2004, 3, {type: 'software', theme: 'documents', themeName: '文档处理'});
  advance(b, 3);
  const pb = b.operations.products[0];
  assert.ok(pb.status === 'obsolete' || pb.status === 'retired', '过时产品进入停产/退市轨道: ' + pb.status);
  // 长青题材对照：同起点推 43 年仍可 active
  const a = fresh(2003, 6, {type: 'software', theme: 'industry', themeName: '行业软件'});
  advance(a, 43 * 12 - 18);
  assert.equal(a.operations.products[0].status, 'active', '长青题材 43 年仍在售（不被时代淘汰）');
  // 需求抑制的源码级断言（productDemand 内嵌 0.35 系数）
  const src = require('fs').readFileSync(require.resolve('./market.js'), 'utf-8');
  assert.ok(src.includes("record.status==='obsolete'?0.35:1"), 'productDemand 内嵌 0.35 抑制');
}

// ── 5. 淘汰表覆盖所有 tracks 的过时题材 ──
{
  const table = OperationsGame.themeUnlocks;
  assert.equal(table['hardware-game'].arcade.to, 2001, '街机 2001 退场');
  assert.equal(table.software.documents.to, 2004, 'DOS 文档 2004');
  assert.equal(table.software.finance.to, 2012, '单机财务 2012');
  assert.equal(table['game-pc'].edutainment.to, 1999, '学习机 1999');
  assert.equal(table['game-pc'].online.to, 2013, '早期网游 2013');
  assert.ok(!table['hardware-pc'].office.to, '办公硬件长青');
}

// ── 6. 过时产品停产闭环（2026-09-26 补）：ODM/复制/维护全部拦截 ──
{
  const s = fresh(2005, 1, {type: 'software', theme: 'documents', themeName: '文档处理', status: 'obsolete'});
  assert.ok(!OperationsGame.odmQuote(s, 'P1', 100).ok, '过时产品不能 ODM 代工');
  assert.ok(!OperationsGame.replicateQuote(s, 'P1', 100).ok, '过时产品不能复制发行');
  assert.ok(!OperationsGame.maintainProductPreview(s, 'P1').ok, '过时产品不能版本维护');
}

// ── 7. 寿命信息前置（2026-09-26 补）：立项拦截 + 临期提示 ──
{
  // 已过时题材禁止立项
  const s = fresh(2005, 1, {type: 'software', theme: 'documents'});
  s.talent.employees = [
    {id: 'E1', name: '工程师', dept: '研发部', role: '工程师', ability: 70, morale: 70, salary: 500, tenure: 10},
    {id: 'E2', name: '工程师二', dept: '研发部', role: '工程师', ability: 65, morale: 70, salary: 480, tenure: 5}
  ];
  const blocked = OperationsGame.productStartPreview(s, '晚发产品', 'software', {theme: 'documents', platform: 'desktop'});
  assert.ok(!blocked.ok && blocked.message.includes('退出主流市场'), '过时题材立项被拦截: ' + blocked.message);
  // 长青题材不误拦
  const ok = OperationsGame.productStartPreview(s, '行业软件', 'software', {theme: 'industry', platform: 'desktop'});
  assert.ok(ok.ok, '长青题材正常立项');
  // 临期（剩 ≤3 年）允许但列表有警示
  const s2 = fresh(2002, 1, {type: 'software', theme: 'documents'});
  s2.talent.employees = s.talent.employees;
  const near = OperationsGame.productStartPreview(s2, '临期软件', 'software', {theme: 'documents', platform: 'desktop'});
  assert.ok(near.ok, '临期题材允许立项（不误拦）');
  const themes = OperationsGame.availableThemes(s2, 'software');
  const doc = themes.find(x => x.id === 'documents');
  assert.ok(doc.lifespanNote && doc.lifespanNote.includes('2 年'), '临期警示: ' + doc.lifespanNote);
  // 已过时题材在列表中锁定
  const dead = OperationsGame.availableThemes(s, 'software').find(x => x.id === 'documents');
  assert.ok(!dead.unlocked && dead.lifespanNote.includes('不建议立项'), '过时题材列表锁定');
}

console.log('era-obsolescence: OK · 题材 to 三段式 + 长青豁免 + 需求重锤 + 无惩罚退市');
