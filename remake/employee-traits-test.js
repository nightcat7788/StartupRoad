// 员工个性 trait（2026-09-26）
// 设计不变量：①入职掷 1-2 trait（seeded）②相容矩阵驱动协同 ③士气基线挂结算
// ④挖角抗性派生 ⑤老员工无 traits 完全兼容 ⑥纯读函数不动老口径
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function fresh(year) {
  const s = {version: 2, company: '个性测试', ceoName: 'x', year: year || 1995, month: 1, months: ((year || 1995) - 1984) * 12,
    cash: 100000000, rep: 50, staff: 0, ability: 0, current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame])
    g.ensure(s);
  return s;
}

// ── 1. trait 表完备：6 种、相容矩阵对称合理 ──
{
  const T = TalentGame.EMPLOYEE_TRAITS;
  // 2026-09-27 时代特质加入：纯个性 6 个（永驻） + 时代特质按年代进出（当前 6 个全在）
  const TRAITS_PURE = ['perfectionist','mentor','eager','steady','impulsive','nightowl'];
  assert(TRAITS_PURE.every(k=>T[k]&&T[k].name&&T[k].desc),'六种纯个性定义完整');
  Object.keys(T).forEach(k=>assert.ok(T[k].name&&T[k].desc,k+' 定义完整'));
  // 相容判定
  assert.equal(TalentGame.traitCompat({traits: ['perfectionist']}, {traits: ['steady']}), 1, '完美主义×沉稳 相投');
  assert.equal(TalentGame.traitCompat({traits: ['perfectionist']}, {traits: ['impulsive']}), -1, '完美主义×急脾气 冲突');
  assert.equal(TalentGame.traitCompat({traits: ['mentor']}, {traits: ['eager']}), 1, '乐于带人×冲劲 相投');
  assert.equal(TalentGame.traitCompat({traits: ['nightowl']}, {traits: ['eager']}), -1, '夜猫子×冲劲 冲突');
  assert.equal(TalentGame.traitCompat({traits: ['mentor']}, {traits: ['nightowl']}), 0, '无感组合');
}

// ── 2. 入职掷 trait（seeded、1-2 个、新员工有值）──
{
  const s = fresh();
  // 扩工位（办公室 12 座，研发部默认 4 分配）——直接给足分配
  s.talent.deptAlloc = {研发部: 8, 销售部: 2, 供应链: 2};
  for (let i = 0; i < 8; i++) TalentGame.hireOrdinary(s, '研发部');
  assert.ok(s.talent.employees.length >= 4, '招聘人数');
  s.talent.employees.forEach(e => {
    assert.ok(Array.isArray(e.traits) && e.traits.length >= 1 && e.traits.length <= 2,
      e.name + ' 的 traits 数量 1-2: ' + JSON.stringify(e.traits));
    e.traits.forEach(k => assert.ok(TalentGame.EMPLOYEE_TRAITS[k], k + ' 是合法 trait'));
  });
  // 同种子确定性
  const s2 = fresh();
  s2.talent.deptAlloc = {研发部: 8, 销售部: 2, 供应链: 2};
  for (let i = 0; i < 3; i++) TalentGame.hireOrdinary(s2, '研发部');
  assert.deepEqual(s.talent.employees.slice(0, 3).map(e => e.traits),
    s2.talent.employees.map(e => e.traits), '同种子 traits 一致');
}

// ── 3. 士气基线与挖角抗性（纯读派生）──
{
  assert.equal(TalentGame.traitMoraleBase({traits: ['mentor']}), 2, 'mentor +2');
  assert.equal(TalentGame.traitMoraleBase({traits: ['impulsive']}), -1, 'impulsive -1');
  assert.equal(TalentGame.traitMoraleBase({traits: ['mentor', 'steady']}), 4, '叠加');
  assert.equal(TalentGame.traitMoraleBase({}), 0, '老员工兼容');
  // traitDigResist 包装器已删（2026-09-29 死代码清理）：直接校验特质表的抗挖掘字段，
  // 该字段仍被挖角难度模型消费，表数据不能丢。
  assert.ok(Math.abs((TalentGame.EMPLOYEE_TRAITS.mentor.diggingResist || 0) - .15) < 1e-9, 'mentor 抗挖掘 .15');
  const resistKeys = Object.keys(TalentGame.EMPLOYEE_TRAITS).filter(k => (TalentGame.EMPLOYEE_TRAITS[k].diggingResist || 0) > 0);
  assert.ok(resistKeys.length >= 3, '抗挖掘特质应至少 3 个: ' + resistKeys.join(','));
}

// ── 4. 协同升级：个性相投计入 pairs、冲突计入 conflicts（源码级+行为级）──
{
  const src = require('fs').readFileSync(require.resolve('./talent.js'), 'utf-8');
  assert.ok(src.includes('var compat=traitCompat(a,b)'), 'synergyDelta 融合个性相容');
  assert.ok(src.includes('traitMoraleBase(e)'), '士气结算挂 trait 基线');
  // 行为级：冲突组合的部门士气应低于相投组合（长跑对比）
  const sA = fresh(), sB = fresh();
  // 直接构造两组部门。level 必填——绩效评级按 level 计分，缺字段会算成
  // NaN 一律判 C，两月后触发绩效淘汰把对照组的人清空，士气对比就归零了
  // （2026-09-26 踩过）。真实员工一律 level:1，这里照抄。
  sA.talent.employees = [
    {id: 'A1', name: '稳', dept: '研发部', role: '工程师', ability: 60, morale: 60, salary: 500, level: 1, traits: ['steady'], arrears: 0},
    {id: 'A2', name: '导', dept: '研发部', role: '工程师', ability: 60, morale: 60, salary: 500, level: 1, traits: ['mentor'], arrears: 0}];
  sB.talent.employees = [
    {id: 'B1', name: '完', dept: '研发部', role: '工程师', ability: 60, morale: 60, salary: 500, level: 1, traits: ['perfectionist'], arrears: 0},
    {id: 'B2', name: '急', dept: '研发部', role: '工程师', ability: 60, morale: 60, salary: 500, level: 1, traits: ['impulsive'], arrears: 0}];
  const run = s => { for (let i = 0; i < 12; i++) TalentGame.settleMonth(s); };
  run(sA); run(sB);
  const mA = sA.talent.employees.reduce((n, e) => n + e.morale, 0);
  const mB = sB.talent.employees.reduce((n, e) => n + e.morale, 0);
  assert.ok(mA > mB, '相投组合士气高于冲突组合: ' + mA + ' vs ' + mB);
}

// ── 5. 挖角抗性接入（源码级）──
{
  const src = require('fs').readFileSync(require.resolve('./talent.js'), 'utf-8');
  assert.ok(src.includes('diggingResist'), '挖角判定挂抗性字段');
}

console.log('employee-traits: OK · 六种个性 + 相容矩阵 + 士气基线 + 挖角抗性 + 老档兼容');
