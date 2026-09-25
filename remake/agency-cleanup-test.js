// 代理到期 → 库存清理（2026-09-25）
// 设计要点：代理合同到期/产品过周期后，库存必须有明确出路，不能停在"按兵不动就永远放着"。
// 三方案一次性执行，差别在回收金额与副作用；preview 必须纯读（与 settle 同口径）。
const assert=require('node:assert/strict');
global.window=global;
require('./rng.js');
require('./cash.js');
require('./history.js');
require('./progression.js');
require('./report.js');
require('./operations.js');
require('./market.js');
require('./company.js');
require('./talent.js');
require('./estate.js');

function fresh(year){
  const s={version:2,company:'CLEAN',ceoName:'x',year:year||1988,month:6,months:(year||1988-1984)*12,
    cash:1000000,rep:40,staff:3,ability:60,current:null,history:[],messages:1};
  MarketGame.ensure(s);OperationsGame.ensure(s);TalentGame.ensure(s);CompanyGame.ensure(s);EstateGame.ensure(s);
  MarketGame.signAgency(s,'calc');
  s.market.agencies[0].inventory=500;
  s.market.agencies[0].price=800;
  s.market.agencies[0].cost=600;
  return s;
}
function toPhaseout(a){a.status='phaseout';a.monthsLeft=0;a.transitionMonths=0;return a}

// ── 1. preview 纯读：不改动任何状态（settle 与 preview 必须同口径）──
{
  const s=fresh(),a=toPhaseout(s.market.agencies[0]),snapshot=JSON.stringify(s);
  const q=MarketGame.agencyInventoryCleanupPreview(s,a.id);
  assert.equal(q.ok,true);
  assert.equal(q.inventory,500);
  assert.equal(q.price,800);assert.equal(q.cost,600);
  assert.equal(q.plans.length,3,'三方案：折价清仓 / 批量批发 / 销毁清零');
  assert.equal(JSON.stringify(s),snapshot,'preview 必须纯读');
}

// ── 2. 回收金额排序：折价清仓 > 批量批发 > 销毁(0) ──
{
  const s=fresh(),a=toPhaseout(s.market.agencies[0]);
  const q=MarketGame.agencyInventoryCleanupPreview(s,a.id);
  const rev={};q.plans.forEach(p=>rev[p.id]=p.revenue);
  assert.equal(rev.liquidate,Math.floor(800*500*0.5),'折价清仓 = 50%×售价');
  assert.equal(rev.wholesale,Math.floor(600*500*0.12),'批量批发 = 12%×成本');
  assert.equal(rev.scrap,0,'销毁零回收');
  assert.ok(rev.liquidate>rev.wholesale,'清仓回收必须高于批发残值');
}

// ── 3. 折价清仓真的出清 + 真回款（与 preview 同口径）──
{
  const s=fresh(),a=toPhaseout(s.market.agencies[0]);
  const q=MarketGame.agencyInventoryCleanupPreview(s,a.id);
  const promised=q.plans.find(function(p){return p.id==='liquidate'}).revenue;
  const cash0=s.cash;
  const r=MarketGame.liquidateAgencyInventory(s,a.id,500);
  assert.equal(r.ok,true);
  assert.equal(a.inventory,0,'折价清仓后库存清零');
  assert.equal(s.cash-promised,cash0,'回款金额必须与 preview 预告一致');
  assert.ok(s.cash>cash0,'必须真实现金回款，而不是只改数字');
}

// ── 4. 批发 / 销毁分别扣库存，且现有销量与收入统计不倒退 ──
{
  const s=fresh(),a=toPhaseout(s.market.agencies[0]);
  const sold0=a.sold||0,revenue0=a.revenue||0,cash0=s.cash;
  assert.equal(MarketGame.wholesaleAgencyInventory(s,a.id,120).ok,true);
  assert.equal(a.inventory,380);
  assert.equal(s.cash-cash0,Math.floor(600*120*0.12));
  assert.ok((a.revenue||0)>=revenue0);
  assert.equal((a.sold||0),sold0,'批发不算作零售销量');
  assert.equal(MarketGame.scrapAgencyInventory(s,a.id,80).ok,true);
  assert.equal(a.inventory,300,'销毁只扣库存，无回款');
  assert.equal(s.cash-cash0,Math.floor(600*120*0.12),'销毁后现金不再变化');
}

// ── 5. 边界：超量 / 零库存 / 未知合同 ──
{
  const s=fresh(),a=toPhaseout(s.market.agencies[0]);
  assert.equal(MarketGame.scrapAgencyInventory(s,a.id,501).ok,false,'超量必须被拒');
  assert.equal(MarketGame.scrapAgencyInventory(s,a.id,0).ok,false,'零数量必须被拒');
  assert.equal(MarketGame.wholesaleAgencyInventory(s,a.id,-5).ok,false,'负数必须被拒');
  assert.equal(MarketGame.agencyInventoryCleanupPreview(s,'NO-SUCH-ID').ok,false,'未知合同必须被拒');
  a.inventory=0;
  assert.equal(MarketGame.agencyInventoryCleanupPreview(s,a.id).ok,false,'零库存无需清理');
  assert.equal(MarketGame.liquidateAgencyInventory(s,a.id,10).ok,false,'零库存不能清理');
}

// ── 6. 到期与退市是派生状态：phaseout 出现在"产品过了市场周期"，retired 在其后一年 ──
{
  const s=fresh(),a=s.market.agencies[0];
  assert.equal(MarketGame.agencyStatus(s,a),'active','签约后在有效期内');
  assert.equal(MarketGame.agencyStatus(s,toPhaseout(a)),'phaseout','过了市场周期即停进货清库存');
  assert.equal(MarketGame.agencyStatus(s,Object.assign({},a,{status:'retired'})),'retired');
}

console.log('agency-cleanup: OK · 代理到期库存清理三方案 + 边界 + 派生状态');
