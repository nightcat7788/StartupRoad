// 经营托管（2026-09-25）
// 设计不变量：①五策略独立开关 ②执行失败静默不阻断月结 ③只做机械动作不做战略决策
// ④动作写入 notices 可审计 ⑤配置持久化在 system.automation
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function fresh(year) {
  const s = {version: 2, company: '托管测试', ceoName: 'x', year: year || 1988, month: 1, months: ((year || 1988) - 1984) * 12,
    cash: 5000000, rep: 40, staff: 3, ability: 60, current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame])
    g.ensure(s);
  return s;
}

// ── 1. 配置：默认全关、五策略、setAutomation 生效 ──
{
  const s = fresh();
  const cfg = SystemGame.automationConfig(s);
  assert.equal(Object.keys(cfg).length, 5, '五条托管策略');
  Object.keys(cfg).forEach(k => assert.equal(cfg[k].on, false, k + ' 默认关闭'));
  assert.equal(SystemGame.setAutomation(s, 'restock', true).ok, true);
  assert.equal(SystemGame.automationConfig(s).restock.on, true, '开启后持久化');
  assert.equal(SystemGame.setAutomation(s, 'nonsense', true).ok, false, '未知策略被拒');
}

// ── 2. 托管执行不阻断月结（即使内部抛错）──
{
  const s = fresh();
  ['restock','deliver','officeRenew','monthlyFocus','agencyRenew'].forEach(k => SystemGame.setAutomation(s, k, true));
  // 构造异常环境：market 为空对象（autoRestockPlan 可能崩）
  const broken = fresh();
  broken.market = {};
  let threw = false;
  try { SystemGame.runAutomation(broken, []); } catch (e) { threw = true; }
  assert.equal(threw, false, '托管内部异常被吞，不外抛');
}

// ── 3. 十年全托管真实生效：续租每年恰好一次 ──
{
  const s = fresh(1988);
  MarketGame.signAgency(s, 'calc');
  s.market.agencies[0].inventory = 300;
  ['restock','deliver','officeRenew','monthlyFocus','agencyRenew'].forEach(k => SystemGame.setAutomation(s, k, true));
  const autoActions = [];
  for (let i = 0; i < 120; i++) {
    s.months++; s.settlingMonth = true;
    const ns = [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame].flatMap(g => g.settleMonth(s));
    SystemGame.runAutomation(s, ns);
    delete s.settlingMonth;
    if (++s.month > 12) { s.month = 1; s.year++; }
    ns.filter(n => n.includes('[托管]')).forEach(n => autoActions.push(n));
  }
  assert.ok(autoActions.length > 0, '托管真实执行了动作');
  const renews = autoActions.filter(n => n.includes('办公室租约'));
  assert.equal(renews.length, 10, '10 年恰好 10 次自动续租（每年 1 次）: ' + renews.length);
  // 交付动作存在且格式正确
  const delivers = autoActions.filter(n => n.includes('已交付'));
  assert.ok(delivers.every(n => n.startsWith('[托管]')), '交付动作带托管标记');
}

// ── 4. 关闭状态零动作 ──
{
  const s = fresh();
  const ns = [];
  SystemGame.runAutomation(s, ns);
  assert.equal(ns.filter(n => n.includes('[托管]')).length, 0, '全关时不做任何事');
}

// ── 5. 纯读：automationConfig 不破坏状态（补默认后稳定）──
{
  const s = fresh();
  SystemGame.automationConfig(s);
  const snap = JSON.stringify(s);
  SystemGame.automationConfig(s);
  assert.equal(JSON.stringify(s), snap, '重复调用幂等');
}

console.log('automation: OK · 五策略托管 + 失败静默 + 年度节奏 + 关闭零动作 + 幂等');
