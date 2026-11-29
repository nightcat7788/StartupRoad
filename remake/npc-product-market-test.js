const assert=require('node:assert/strict');
global.window=global;
require('./progression.js');require('./history.js');require('./report.js');require('./estate.js');require('./talent.js');require('./company.js');require('./operations.js');require('./market.js');

function fixture(){
  const s={year:1984,month:1,months:1,cash:5000000,rep:40,operations:{products:[],orders:[],history:[]},report:{chronicle:[],months:[]}};
  CompanyGame.ensure(s);s.companyFinance.safetyCash=0;MarketGame.npcState(s);
  const p=s.market.npcReleases.find(x=>x.status==='released');
  p.inventory=100;p.inventoryCost=5000;p.quality=70;p.lastPrice=1000;p.archetypeId='pc';p.salesHistory=[{date:'1984年1月',qty:20,revenue:20000}];
  return {s,p};
}

// NPC 自研产品进入代理目录，签约不含库存，也不会重复签约。
{
  const {s,p}=fixture();
  const offers=MarketGame.npcProductAgencyOffers(s);
  assert(offers.some(x=>x.product.id===p.id),'NPC 在售产品应进入可代理目录');
  const q=MarketGame.npcProductAgencyPreview(s,p.id);
  assert(q.ok&&q.canAfford);assert.equal(q.stock,100);
  const cash=s.cash,npc=s.market.competitors.find(x=>x.id===p.npcId),asset=npc.asset;
  const signed=MarketGame.signNpcProductAgency(s,p.id);
  assert(signed.ok,signed.message);assert.equal(s.cash,cash-q.fee);assert.equal(npc.asset,asset+q.fee);
  assert.equal(signed.agency.inventory,0,'代理签约不得凭空送货');
  const after=JSON.stringify(s);assert(!MarketGame.signNpcProductAgency(s,p.id).ok);assert.equal(JSON.stringify(s),after,'重复签约必须无副作用');
}

// 备货是 NPC 库存 → 玩家库存的真实转移，同时结算对方收入与库存成本。
{
  const {s,p}=fixture();MarketGame.signNpcProductAgency(s,p.id);const agency=s.market.agencies[0],npc=s.market.competitors.find(x=>x.id===p.npcId);
  const q=MarketGame.restockPreview(s,agency.id,5);assert(q.ok,q.message);assert.equal(q.npcStockAfter,95);
  const cash=s.cash,asset=npc.asset;
  assert(MarketGame.restock(s,agency.id,5).ok);assert.equal(agency.inventory,5);assert.equal(p.inventory,95);
  assert.equal(s.cash,cash-q.total);assert.equal(p.inventoryCost,4750);
  assert.equal(p.salesHistory[0].qty,25,'NPC 销售记录应包含玩家提货');
  assert.equal(npc.asset,asset+q.total-250,'NPC 资产只增加本次真实毛利');
  const after=JSON.stringify(s);assert(!MarketGame.restock(s,agency.id,96).ok,'不得超出 NPC 真实库存');assert.equal(JSON.stringify(s),after);
}

// 代理期内不能直接收购；终止合同后，单产品权益与库存只转移一次。
{
  const {s,p}=fixture();MarketGame.signNpcProductAgency(s,p.id);
  assert(!MarketGame.npcProductAcquisitionPreview(s,p.id).ok,'有效代理合同必须先终止');
  assert(MarketGame.terminateAgency(s,s.market.agencies[0].id).ok);
  const q=MarketGame.npcProductAcquisitionPreview(s,p.id);assert(q.ok,q.message);assert(q.price>0);
  const cash=s.cash,npc=s.market.competitors.find(x=>x.id===p.npcId),asset=npc.asset;
  const result=MarketGame.acquireNpcProduct(s,p.id);assert(result.ok,result.message);
  assert.equal(s.cash,cash-q.price,'收购款只扣一次');assert.equal(npc.asset,asset+q.price-q.inventoryValue);
  assert.equal(p.status,'acquired');assert.equal(p.inventory,0);assert.equal(p.inventoryCost,0);
  assert.equal(result.product.inventory,100,'库存转入玩家产品');assert.equal(result.product.acquiredFrom,p.npcId);
  assert.equal(result.product.sold,0);assert.equal(result.product.revenue,0);assert.equal(result.product.salesHistory.length,0,'收购不得搬运 NPC 历史销量（防白拿年度评选）');
  assert.equal(result.product.pricedYear,1984,'收购价必须挂玩家侧口径并设 pricedYear（防次月重挂跳变）');
  const acqBand=OperationsGame.priceBand(s,result.product.type);assert(result.product.price>=acqBand.floor&&result.product.price<=acqBand.ceiling,'收购挂牌价应落在玩家价格带内');
  assert(MarketGame.catalog(s,true).some(x=>x.source==='own'&&x.id===result.product.id),'收购产品进入玩家产品线');
  assert(s.market.npcProductAcquisitions.length===1);assert(s.report.chronicle[0].text.includes('收购'));
  const after=JSON.stringify(s);assert(!MarketGame.acquireNpcProduct(s,p.id).ok);assert.equal(JSON.stringify(s),after,'重复收购必须无副作用');
  const history=JSON.stringify(p.salesHistory);MarketGame.settleMonth(s);assert.equal(JSON.stringify(p.salesHistory),history,'NPC 月结不得继续销售已收购产品');
}

// 对方停止供货后不能补货，玩家已有代理库存仍可清售。
{
  const {s,p}=fixture();MarketGame.signNpcProductAgency(s,p.id);const agency=s.market.agencies[0];agency.inventory=8;p.status='retired';
  assert.equal(MarketGame.agencyStatus(s,agency),'phaseout');assert(!MarketGame.restockPreview(s,agency.id,5).ok);
  assert(MarketGame.catalog(s,true).some(x=>x.id===agency.id&&x.inventory===8),'既有代理库存不得被删除');
}

console.log('NPC PRODUCT MARKET PASS · 真实产品代理 / 库存与收入转移 / 单产品收购 / 退市与防重复结算');
