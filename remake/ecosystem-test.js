// 五轨化与生态骨架（2026-09-24 阶段 1）回归测试。
// 验证：types 5 类 key + 老 key 别名 + 老存档 type 迁移 + product.ecosystem 默认值 +
// startProduct 接受 options.ecosystem + toolingQuote 扩展为 hardware-pc/hardware-game +
// market.js ECOSYSTEM_VOLUME 与 ecosystemStatus() 出口。
// 不验证销量公式接入（阶段 2 NPC 发布系统落地后再补）。

const assert = require('node:assert/strict');
global.window = global;
for (const name of ['cash', 'rng', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

const mkS = (year) => {
  const s = {version: 2, company: '生态测试', ceoName: 'c', year, month: 1, months: 0,
    cash: 9000000, rep: 20, staff: 0, ability: 0, current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame])
    g.ensure(s);
  return s;
};
function hire(s, n) { for (let i = 0; i < n; i++) TalentGame.hireOrdinary(s, '研发部'); }

// ── 1. types 表 5 类 key 都存在且 basePrice 正确 ──
assert.equal(OperationsGame.types.software.basePrice, 1100, '软件基价 1100');
assert.equal(OperationsGame.types['hardware-pc'].basePrice, 3800, 'PC 硬件基价 3800');
assert.equal(OperationsGame.types['hardware-game'].basePrice, 2400, '游戏机硬件基价 2400');
assert.equal(OperationsGame.types['game-pc'].basePrice, 1500, 'PC 游戏基价 1500');
assert.equal(OperationsGame.types['game-gameconsole'].basePrice, 1500, '游戏机游戏基价 1500');
assert.ok(OperationsGame.types['hardware-game'].eras.length >= 4, '游戏机硬件至少 4 个 era 名');

// 老 key 别名兜底（type=hardware/type=game 走 PC 路径）
assert.strictEqual(OperationsGame.types.hardware, OperationsGame.types['hardware-pc'], '老 hardware 别名→hardware-pc');
assert.strictEqual(OperationsGame.types.game, OperationsGame.types['game-pc'], '老 game 别名→game-pc');

// ── 2. trackProfiles 5 类 + 老 key 别名 ──
const tp = (t) => OperationsGame.types[t] && t in OperationsGame.types;
['software', 'hardware-pc', 'hardware-game', 'game-pc', 'game-gameconsole'].forEach(t => {
  assert.ok(OperationsGame.types[t], 'types[' + t + '] 存在');
});
// 老 trackProfile('hardware') 仍能取到配置（用于 release/releasePreview 的产品 type）
assert.strictEqual(OperationsGame.types.hardware.basePrice, 3800, '老 hardware 走 PC 路径');

// ── 3. 老存档 type 迁移 + ecosystem 默认值 ──
const oldSave = JSON.parse(JSON.stringify({
  operations: {products: [
    {id: 'P-1', name: '老兼容机', type: 'hardware', inventory: 0, sold: 0, revenue: 0, defects: 0, invested: 30000, marketFit: 100, score: 60, review: {total: 24}},
    {id: 'P-2', name: '老游戏', type: 'game', inventory: 0, sold: 0, revenue: 0, defects: 0, invested: 30000, marketFit: 100, score: 60, review: {total: 24}}
  ], project: null, history: []}
}));
// 直接调用 ensure 走兜底路径
OperationsGame.ensure(oldSave);
assert.equal(oldSave.operations.products[0].type, 'hardware-pc', '老 hardware 迁移为 hardware-pc');
assert.equal(oldSave.operations.products[1].type, 'game-pc', '老 game 迁移为 game-pc');
assert.ok(oldSave.operations.products[0].ecosystem, '老产品补 ecosystem 默认值');
assert.equal(oldSave.operations.products[0].ecosystem.kind, 'platform');
assert.equal(oldSave.operations.products[0].ecosystem.id, 'desktop');
assert.equal(oldSave.operations.products[0].ecosystem.synced, true);

// ── 4. startProduct 接受 5 类 + 老 key 兜底为新 key ──
const s = mkS(1984); hire(s, 3);
const r1 = OperationsGame.startProduct(s, 'PC 兼容机', 'hardware-pc', {platform: 'desktop'});
assert.ok(r1.ok, 'hardware-pc 启动 OK');
assert.equal(s.operations.project.type, 'hardware-pc');
assert.equal(s.operations.project.ecosystem.id, 'desktop');

const s_hw = mkS(1984); hire(s_hw, 3);
const r2 = OperationsGame.startProduct(s_hw, '街机主板', 'hardware-game', {platform: 'arcade'});
assert.ok(r2.ok, 'hardware-game 启动 OK');
assert.equal(s_hw.operations.project.type, 'hardware-game');

// 老 key 仍可启动（fallback 到 PC 路径）
const s2 = mkS(1984); hire(s2, 3);
const r3 = OperationsGame.startProduct(s2, '老兼容机', 'hardware', {platform: 'desktop'});
assert.ok(r3.ok, '老 hardware 启动 OK（fallback to hardware-pc）');
assert.equal(s2.operations.project.type, 'hardware-pc');

// ── 5. startProduct options.ecosystem 写入项目 ──
const s3 = mkS(1984); hire(s3, 3);
const r4 = OperationsGame.startProduct(s3, '配套产品', 'software', {
  platform: 'desktop',
  ecosystem: {kind: 'npc_product', id: 'xinghe-pc-1986', synced: true}
});
assert.ok(r4.ok, 'ecosystem 选项被接受');
assert.equal(s3.operations.project.ecosystem.kind, 'npc_product');
assert.equal(s3.operations.project.ecosystem.id, 'xinghe-pc-1986');

// ── 6. toolingQuote 扩展为 hardware-pc 与 hardware-game 都触发 ──
const s4 = mkS(1984); hire(s4, 3);
OperationsGame.startProduct(s4, 'PC 兼容机', 'hardware-pc', {platform: 'desktop'});
s4.operations.project.status = 'ready';
const tq1 = OperationsGame.toolingQuote(s4);
assert.ok(tq1.applies, 'hardware-pc 触发试产认证');

const s5 = mkS(1984); hire(s5, 3);
OperationsGame.startProduct(s5, '街机主板', 'hardware-game', {platform: 'arcade'});
s5.operations.project.status = 'ready';
const tq2 = OperationsGame.toolingQuote(s5);
assert.ok(tq2.applies, 'hardware-game 触发试产认证');

// ── 7. 软件/游戏不触发试产 ──
const s6 = mkS(1984); hire(s6, 3);
OperationsGame.startProduct(s6, '办公软件', 'software', {platform: 'desktop'});
s6.operations.project.status = 'ready';
assert.equal(OperationsGame.toolingQuote(s6).applies, false, '软件不触发试产');

// ── 8. ECOSYSTEM_VOLUME 与 ecosystemStatus 出口 ──
assert.ok(MarketGame.ECOSYSTEM_VOLUME, 'ECOSYSTEM_VOLUME 导出');
assert.equal(typeof MarketGame.ECOSYSTEM_VOLUME.synced, 'number');
assert.equal(typeof MarketGame.ECOSYSTEM_VOLUME.delayed, 'number');
assert.equal(typeof MarketGame.ECOSYSTEM_VOLUME.obsolete, 'number');

const sample = {id: 'P', name: 'T', type: 'software', ecosystem: {kind: 'platform', id: 'desktop', synced: true}};
const st = MarketGame.ecosystemStatus(s4, sample);
assert.equal(st.key, 'platform');
assert.equal(st.label, '通用平台');
assert.equal(st.synced, true);

// 阶段 2：玩家配套 xinghe 第一代兼容机（1984 已发布），应判定 synced → ×1.3
const xinghe1984 = {id: 'P2', name: '兼容配套', type: 'hardware-pc',
  ecosystem: {kind: 'npc_product', id: 'xinghe', generation: 1}};
const st2 = MarketGame.ecosystemStatus({year: 1984, month: 1, market: {ecosystem: {products: [], released: {}}}}, xinghe1984);
// 1984 年 xinghe hardware-pc 第一代已发布（同 from=1984 ≤ 当前 1984）
assert.equal(st2.key, 'npc_product_synced', 'xinghe 1984 hardware-pc 第一代 synced');
assert.equal(st2.volume, MarketGame.ECOSYSTEM_VOLUME.synced);

// 玩家配套 xinghe 第二代（1989 发布），但 1984 年还没发布 → 视为超前配套 ahead → synced（提前布局奖励）
const xinghe1989 = {id: 'P3', name: '配套第二代', type: 'hardware-pc',
  ecosystem: {kind: 'npc_product', id: 'xinghe', generation: 2}};
const st3 = MarketGame.ecosystemStatus({year: 1984, month: 1, market: {ecosystem: {products: [], released: {}}}}, xinghe1989);
assert.equal(st3.key, 'npc_product_ahead', '超前配套 ahead → 享 synced 加成');
assert.equal(st3.volume, MarketGame.ECOSYSTEM_VOLUME.synced);

// 玩家配套 xinghe 第一代，1986 年（xinghe 第二代 1989 发布，玩家落后 0 代）→ synced
const st4 = MarketGame.ecosystemStatus({year: 1986, month: 1, market: {ecosystem: {products: [], released: {}}}}, xinghe1984);
assert.equal(st4.key, 'npc_product_synced');

// 玩家配套 xinghe 第一代，1991 年（xinghe 第二代 1989 已发布，落后 1 代）→ synced
const st5 = MarketGame.ecosystemStatus({year: 1991, month: 1, market: {ecosystem: {products: [], released: {}}}}, xinghe1984);
assert.equal(st5.key, 'npc_product_synced', '落后 1 代仍属 synced');

// 玩家配套 xinghe 第一代，1995 年（xinghe 第三代 1994 已发布，落后 2 代）→ delayed
const st6 = MarketGame.ecosystemStatus({year: 1995, month: 1, market: {ecosystem: {products: [], released: {}}}}, xinghe1984);
assert.equal(st6.key, 'npc_product_delayed', '落后 2 代 → delayed ×1.1');
assert.equal(st6.volume, MarketGame.ECOSYSTEM_VOLUME.delayed);

// 玩家配套通用平台 → volume 1.0，不享受加成也不受 NPC 退市拖累
const desktopProd = {id: 'P4', name: '桌面软件', type: 'software',
  ecosystem: {kind: 'platform', id: 'desktop', synced: true}};
const st7 = MarketGame.ecosystemStatus({year: 1995, month: 1, market: {ecosystem: {products: [], released: {}}}}, desktopProd);
assert.equal(st7.volume, 1.0);

// ── 9. NPC 发布机制：npcPublishedProducts 按当前年份增量记录 ──
const pubS = {year: 1985, month: 1, market: {ecosystem: {products: [], released: {}}}};
MarketGame.npcPublishedProducts(pubS);
var pub1985 = pubS.market.ecosystem.products.filter(function(p){return p.year||(p.from<=1985)});
assert.ok(pub1985.length > 0, '1985 年应至少有一条已发布 NPC 产品');
var xinghe85 = pubS.market.ecosystem.products.filter(function(p){return p.npcId==='xinghe'&&p.type==='hardware-pc'});
assert.equal(xinghe85.length, 1, '1985 年 xinghe hardware-pc 已有第一代');
assert.equal(xinghe85[0].generation, 1);
assert.equal(xinghe85[0].key, 'xinghe:hardware-pc:1');

// 1989 年 xinghe 第二代应发布
const pubS2 = {year: 1989, month: 6, market: {ecosystem: {products: [], released: {}}}};
MarketGame.npcPublishedProducts(pubS2);
var xinghe89 = pubS2.market.ecosystem.products.filter(function(p){return p.npcId==='xinghe'&&p.type==='hardware-pc'});
assert.equal(xinghe89.length, 2, '1989 年 xinghe 应有两代 hardware-pc');
assert.equal(xinghe89[1].generation, 2);

// 已发布的不会被重复追加
MarketGame.npcPublishedProducts(pubS2);
var xinghe89Again = pubS2.market.ecosystem.products.filter(function(p){return p.npcId==='xinghe'&&p.type==='hardware-pc'});
assert.equal(xinghe89Again.length, 2, '重复调用不会追加已发布产品');

// ── 10. ecosystemOpportunities 列出当前在售 NPC 产品 ──
const opp = MarketGame.ecosystemOpportunities(pubS2);
assert.ok(opp.length > 0, '1989 年应至少有一条在售 NPC 产品');
assert.ok(opp.every(function(p){return !p.to||p.to>1989}), 'opportunities 只列出在售（未退市）产品');

// ── 11. 阶段 2 销量系数默认值 1.3 / 1.1 / 0.6 ──
assert.equal(MarketGame.ECOSYSTEM_VOLUME.synced, 1.3);
assert.equal(MarketGame.ECOSYSTEM_VOLUME.delayed, 1.1);
assert.equal(MarketGame.ECOSYSTEM_VOLUME.obsolete, 0.6);

console.log('ECOSYSTEM PASS · types 5 类 / 老 key alias / 老存档迁移 / toolingQuote 扩展 / ecosystemStatus 三档判定 / NPC 发布机制 / 销量系数 1.3-1.1-0.6');