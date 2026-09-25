// NPC 剧本化命运 + 行业动态（2026-09-25）
// 设计不变量：①退出/被并购者永不复活 ②命运三段式只播一次 ③份额守恒 ④通知必达（月结路径）
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function fresh() {
  const s = {version: 2, company: '命运测试', ceoName: 'x', year: 1984, month: 1, months: 0,
    cash: 1000000, rep: 10, staff: 0, ability: 0, current: null, history: [], messages: 1};
  for (const game of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame])
    game.ensure(s);
  return s;
}
function advanceTo(s, year, month) {
  const target = (year - 1984) * 12 + (month - 1);
  while (s.months < target) {
    s.months++; s.settlingMonth = true;
    MarketGame.settleMonth(s); // = settleAll 游戏真实口径
    delete s.settlingMonth;
    if (++s.month > 12) { s.month = 1; s.year++; }
  }
}

// ── 1. 开局格局：史实上 1984 前已入场的惠普/IBM 直接在场 ──
{
  const s = fresh();
  assert.ok(s.market.competitors.some(c => c.id === 'hp-china'), '惠普中国应随新游戏在场');
  assert.ok(s.market.competitors.some(c => c.id === 'ibm-china'), 'IBM 中国应随新游戏在场');
  assert.ok(!s.market.competitors.some(c => c.id === 'lenovo'), '联想 2004 年才入场');
}

// ── 2. 新科命运：1994-4 传闻 → 1994-10 退出，之后永不复活 ──
{
  const s = fresh();
  advanceTo(s, 1994, 5);
  let hist = s.market.competitorLifecycleHistory;
  assert.ok(hist.some(h => h.id === 'newtech' && h.kind === 'rumor'), '新科 1994-4 后应出经营传闻');
  assert.ok(!s.market.competitors.some(c => c.id === 'newtech') === false, '新科传闻期仍在场');
  advanceTo(s, 1994, 11);
  hist = s.market.competitorLifecycleHistory;
  assert.ok(hist.some(h => h.id === 'newtech' && h.kind === 'exit'), '新科 1994-10 应退出');
  assert.ok(!s.market.competitors.some(c => c.id === 'newtech'), '新科退场后不得在场');
  advanceTo(s, 2026, 12); // 再推 32 年
  assert.ok(!s.market.competitors.some(c => c.id === 'newtech'), '新科 32 年后也不得复活');
  const exits = s.market.competitorLifecycleHistory.filter(h => h.id === 'newtech' && h.kind === 'exit');
  assert.equal(exits.length, 1, '退出事件只播报一次（实测曾每月重复）');
}

// ── 3. IBM 被联想收购：份额与资产承接，收购方增强 ──
{
  const s = fresh();
  advanceTo(s, 2005, 4);
  const lenovo = s.market.competitors.find(c => c.id === 'lenovo');
  const ibm = s.market.competitors.find(c => c.id === 'ibm-china');
  assert.ok(lenovo && ibm, '收购完成前两家都在场');
  const lenovoShareBefore = lenovo.share, lenovoAssetBefore = lenovo.asset;
  advanceTo(s, 2005, 6);
  assert.ok(!s.market.competitors.some(c => c.id === 'ibm-china'), 'IBM 2005-5 被 Lenovo 收购后应离场');
  const lenovoAfter = s.market.competitors.find(c => c.id === 'lenovo');
  assert.ok(lenovoAfter.share > lenovoShareBefore, '联想应承接 IBM 份额');
  assert.ok(lenovoAfter.asset > lenovoAssetBefore, '联想应承接 IBM 资产');
  assert.ok(s.market.competitorLifecycleHistory.some(h => h.id === 'ibm-china' && h.kind === 'acquisition' && h.acquirerId === 'lenovo'), '收购事件落史册');
}

// ── 4. 华新/联创：2006 退场 / 2009 被北辰并购 ──
{
  const s = fresh();
  advanceTo(s, 2026, 12);
  assert.ok(!s.market.competitors.some(c => c.id === 'huaxin'), '华新 2006-8 退场');
  assert.ok(!s.market.competitors.some(c => c.id === 'lianchuang'), '联创 2009-3 被并购');
  assert.ok(s.market.competitors.some(c => c.id === 'beichen'), '北辰收购后仍应健在');
  const hist = s.market.competitorLifecycleHistory;
  // 每条命运三段各只一次
  ['newtech', 'ibm-china', 'huaxin', 'lianchuang'].forEach(id => {
    ['exit', 'acquisition'].forEach(kind => {
      const rows = hist.filter(h => h.id === id && h.kind === kind);
      assert.ok(rows.length <= 1, id + ' 的 ' + kind + ' 事件至多一次，实测 ' + rows.length);
    });
  });
}

// ── 5. 43 年全程份额守恒 + 后期新面孔 ──
{
  const s = fresh();
  for (let i = 0; i < 43 * 12; i++) {
    s.months++; s.settlingMonth = true;
    MarketGame.settleMonth(s);
    delete s.settlingMonth;
    if (++s.month > 12) { s.month = 1; s.year++; }
    const sum = s.market.share + s.market.competitors.reduce((n, c) => n + c.share, 0) + s.market.otherShare;
    assert.ok(Math.abs(sum - 100) < 0.6, '份额守恒：' + s.year + '-' + s.month + ' 总和=' + sum);
  }
  assert.ok(s.market.competitors.some(c => c.id === 'lenovo'), '联想 2004 入场');
  assert.ok(s.market.competitors.some(c => c.id === 'yunqi'), '云启 2012 入场');
  assert.ok(s.market.competitors.some(c => c.id === 'zhiyuan'), '智源 2018 入场');
}

// ── 6. 通知必达：命运终局事件必须出现在月结 notices 里 ──
{
  const s = fresh();
  const notices = [];
  const target = (1994 - 1984) * 12 + 10;
  while (s.months < target) {
    s.months++; s.settlingMonth = true;
    notices.push(...MarketGame.settleMonth(s));
    delete s.settlingMonth;
    if (++s.month > 12) { s.month = 1; s.year++; }
  }
  assert.ok(notices.some(n => n.includes('新科电脑在兼容机价格战中失利')), '退出通知必达玩家（曾因 notices 断线而完全不可见）');
}

console.log('npc-fate: OK · 史实命运三段式 + 永不复活 + 份额守恒 + 通知必达');
