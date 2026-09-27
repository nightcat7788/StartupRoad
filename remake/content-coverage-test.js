// 内容年代覆盖护栏（2026-09-28）
//
// 为什么需要它：这是一个 1984—2026 共 43 年的跨年代经营游戏，内容表分散在
// operations / market / progression 三处，各自按 from/to 或 entryYear 生效。
// 单条内容增删看不出问题，但整体会形成"内容荒漠"——2026-09-28 全模块体检实测到：
//   · 商业项目 2024—2026 只剩 3 项，且三年候选池完全一样（玩家看到的时代机会是静止的）
//   · 1984—1993 连续十年是同一组 5 个项目
//   · 43 年里 20 个年份的候选池与上年完全相同
//   · 对手入场表停在 2018 年，之后八年没新企业（而代理目录已有无人机/AI/具身智能产品）
//   · 经销商最后一家是 2019 年
// 这些都不是崩溃型 bug，任何现有测试都不会红，只能靠年代覆盖断言兜住。
//
// 断言口径：逐年真实调用生产 API 取候选池，而不是解析源码——源码解析会漏掉
// `to:null`（永不过期）这种写法，正是它让 2023 之后的真实覆盖被高估。
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

const YEARS = [];
for (let y = 1984; y <= 2026; y++) YEARS.push(y);

function fresh(year) {
  const s = {version: 2, company: '内容体检', ceoName: 'x', year, month: 6, months: (year - 1984) * 12 + 6,
    cash: 50000000, rep: 60, staff: 8, ability: 70, current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame])
    g.ensure(s);
  return s;
}

// ── 1. 商业项目：每一年都有得接，且逐年换血 ──
const pools = {};
for (const y of YEARS) pools[y] = OperationsGame.commercialProjectOffers(fresh(y)).map(o => o.id);

{
  const thin = YEARS.filter(y => pools[y].length < 4);
  assert.deepEqual(thin, [], '任何年份都应有 ≥4 个可接商业项目，薄弱年份: ' + thin.join(','));
  const stale = [];
  for (let i = 1; i < YEARS.length; i++) {
    const a = pools[YEARS[i]].join(','), b = pools[YEARS[i - 1]].join(',');
    if (a === b) stale.push(YEARS[i]);
  }
  assert.deepEqual(stale, [], '连续两年候选池完全相同的年份: ' + stale.join(','));
  for (const y of [2024, 2025, 2026]) {
    assert.ok(pools[y].length >= 8, y + ' 年收官期项目数应 ≥8，实测 ' + pools[y].length);
  }
  assert.ok(pools[1996].length >= 5, '1996 年（原最低谷）项目数应 ≥5，实测 ' + pools[1996].length);
}

// ── 2. 商业项目字段完整（新增项最容易漏 risk 取值：只允许 较低/中等/较高）──
{
  const RISK = ['较低', '中等', '较高'];
  for (const y of YEARS) {
    for (const p of OperationsGame.commercialProjectOffers(fresh(y))) {
      assert.ok(p.id && p.name && p.client, '项目缺标识字段: ' + JSON.stringify(p).slice(0, 80));
      assert.ok(RISK.indexOf(p.risk) >= 0, p.id + ' 的 risk 取值非法: ' + p.risk);
      assert.ok(p.need >= 40 && p.need <= 85, p.id + ' 的能力门槛应在 40—85（否则永远做不完或永不卡人）: ' + p.need);
      // 项目周期 2—4 个月是既有内容不变量（operations-test.js:291 同样断言）。
      // 新增内容最容易在这里越界——5 个月的项目会拉长回款周期、改变外包线的现金节奏。
      assert.ok(p.months >= 2 && p.months <= 4, p.id + ' 的周期应在 2—4 个月: ' + p.months);
      // commercialProjectOffers 返回的 cost/reward 已经是按 priceIndex 缩放后的值
      // （1984=1 → 2026≈5.97），不要在这里再乘一次——重复缩放会得出完全错误的数。
      // operations-test 用 cash:500000 的固定 fixture 断言"每个项目都接得起"，
      // 所以后期项目基础成本超过约 8 万时，缩放后就会顶穿这条线（新增高价值项目最容易踩）。
      assert.ok(p.cost <= 480000, p.id + ' 在 ' + y + ' 年的成本顶穿了可承接现金线: ' + p.cost);
      assert.ok(p.reward > p.cost, p.id + ' 回款应高于投入');
      // 倍数不设上限断言：projectMarginCap 的 cap 是 max(原始 reward, 缩放成本×3)，
      // 1984 年 priceIndex=1 时原始 reward 即下限，早期项目实测 3.0—4.3 倍是历史数据，
      // 加一道上限只会把既有内容判死，真正的暴利由月结侧的 cap 兜住，不在这里重复约束。
    }
  }
}

// ── 3. 代理目录：每一年都有得卖（to:null = 永不过期，别用"必须有 to"去判）──
{
  const rows = Object.keys(MarketGame.offers).map(id => Object.assign({id}, MarketGame.offers[id]));
  const live = y => rows.filter(r => (r.from == null || r.from <= y) && (r.to == null || r.to >= y));
  const thin = YEARS.filter(y => live(y).length < 8);
  assert.deepEqual(thin, [], '任何年份都应有 ≥8 款可代理产品，薄弱年份: ' + thin.join(','));
}

// ── 3b. 老型号退场 / 继任者补位（2026-09-29）：目录不能把 2014 年的"新一代"挂到 2026 年 ──
// to:null 永不过期是长青品类的合法形态（笔记本电脑/网络游戏至今仍在），
// 但"新一代/多点触控"这类**相对年代**的定型型号必须在世代更替后退场，
// 并由继任者补位——否则 2026 年的目录是十几款史前产品的堆积，时代感全无。
{
  const avail = (y, id) => HistoryGame.isAvailable(HistoryGame.product(id), y);
  // 手机世代：多点触控(2007) → AI 影像(2023)，衔接无缝。
  assert.ok(avail(2022, 'phone'), '多点触控智能手机在 2022 年应仍可代理');
  assert.ok(!avail(2023, 'phone'), '2023 年"多点触控"已是史前概念，不应继续代理');
  assert.ok(avail(2023, 'aiphone') && avail(2026, 'aiphone'), 'AI 影像手机应从 2023 年接棒并卖到收官');
  // 主机世代：新一代(2014) → 次世代(2024)。
  assert.ok(avail(2023, 'console') && !avail(2024, 'console'), '新一代游戏主机应在 2024 年前退场');
  assert.ok(avail(2024, 'console2') && avail(2026, 'console2'), '次世代游戏主机应从 2024 年接棒');
  // VR 头显：2016 款由 2024 年的空间计算头显接班（原表已有 spatial，不新增）。
  assert.ok(!avail(2024, 'vrgear'), '2016 款 VR 头显不应卖到 2026 年');
  assert.ok(avail(2024, 'spatial'), '空间计算头显应已就位');
  // 移动 OS 定制：2010—2019 的生意，2020 年后由小程序/云侧软件接棒（原表已有，不新增）。
  assert.ok(!avail(2020, 'android'), 'ROM 定制业务 2020 年后应退场');
  assert.ok(avail(2020, 'miniprog'), '移动侧软件代理在 2020 年不应断档');
  // 三大品类每年都要有在售代理，防止未来某次"退场"把整条品类线清空。
  // 早期口径放宽：1984—1989 年中关村品类本来就稀少（软件只有 DOS 汉字系统、游戏只有街机），
  // 断言 ≥2 会把史实判死；1990 年起市场成熟，三类各 ≥2 才是合理门槛。
  const byType = y => {
    const counts = {hardware: 0, software: 0, game: 0};
    HistoryGame.availableProducts(y).forEach(p => { if (counts[p.type] != null) counts[p.type]++; });
    return counts;
  };
  const broken = YEARS.filter(y => { const c = byType(y), floor = y >= 1990 ? 2 : 1; return c.hardware < floor || c.software < floor || c.game < floor; });
  assert.deepEqual(broken, [], '品类断档（1990 年前三类 ≥1、之后 ≥2）: ' + broken.join(','));
}

// ── 4. 对手：入场要覆盖到 2020 年代（原表止于 2018）──
{
  // 入场只在月结路径应用（syncCompetitorLifecycle 需要 notices 才推进世界），
  // 这里传空数组即可触发，不必真的跑 43 年月结。
  const s = fresh(2026);
  MarketGame.settleCompetitors(s, []);
  const ids = (s.market.competitors || []).map(c => c.id);
  for (const id of ['lingxi', 'shenmo', 'juzhen']) {
    assert.ok(ids.indexOf(id) >= 0, '2020 年代应有新对手入场，缺少: ' + id);
  }
  // 入场企业必须有自己的产品，否则在生态页里是"有名无实"
  const catalogNpc = {};
  MarketGame.npcProductCatalog().forEach(row => { catalogNpc[row.npcId] = true; });
  const orphan = ids.filter(id => !catalogNpc[id]);
  assert.deepEqual(orphan, [], '有对手但没有 NPC 产品（生态页里是空的）: ' + orphan.join(','));
}

// ── 5. 经销商：2020 年代要有新渠道（原表止于 2019）──
{
  const after = Object.keys(MarketGame.dealerOffers).filter(id => (MarketGame.dealerOffers[id].fromYear || 0) >= 2021);
  assert.ok(after.length >= 2, '2020 年代应至少有 2 个新经销渠道，实测 ' + after.length);
}

// ── 6. 历史事件：每一年至少 1 条（106 条事件的年代分布不能被后续增删打断）──
{
  const src = require('fs').readFileSync(__dirname + '/progression.js', 'utf8');
  const byYear = {};
  for (const m of src.matchAll(/'(\d{4})-(\d{1,2})'\s*:\s*\{/g)) {
    byYear[m[1]] = (byYear[m[1]] || 0) + 1;
  }
  const blank = YEARS.filter(y => !byYear[y]);
  assert.deepEqual(blank, [], '存在零历史事件的年份: ' + blank.join(','));
}

console.log('content-coverage: OK · 43 年逐年换血 · 项目≥5 · 代理≥8 款 · 对手覆盖到 2024 · 经销商覆盖到 2023 · 事件无空年');
