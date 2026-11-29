const assert=require('node:assert/strict');
global.window=global;
require('./progression.js');require('./history.js');require('./report.js');require('./estate.js');require('./talent.js');require('./company.js');require('./operations.js');require('./market.js');

const strategyNames={technology:'技术型',channel:'渠道型',value:'性价比型',platform:'平台型'};
const baseStrategies={xinghe:'technology',chenxiao:'channel',yuandong:'value',beichen:'platform'};

function fixture(year=1984,months=1){
  const s={year,month:1,months,cash:5000000,rep:40,operations:{products:[],orders:[],history:[]},report:{chronicle:[],months:[]}};
  CompanyGame.ensure(s);s.companyFinance.safetyCash=0;MarketGame.npcState(s);s.market.store.strategy='pause';
  return s;
}

function npc(s,id){return s.market.competitors.find(x=>x.id===id)}
function advanceMonth(s){
  s.months++;s.month++;
  if(s.month>12){s.month=1;s.year++}
}

// 四家基础企业实际解析出四类策略，季度竞争 AI 与产品策略保持独立。
{
  const s=fixture(),ais={};
  for(const [id,strategyId] of Object.entries(baseStrategies)){
    const c=npc(s,id),strategy=MarketGame.npcProductStrategy(c);
    assert.equal(strategy.id,strategyId,id+' 的产品策略映射');
    assert.equal(strategy.name,strategyNames[strategyId],id+' 的策略名称');
    assert.equal(MarketGame.npcProductStrategies[strategyId].name,strategyNames[strategyId]);
    ais[id]=c.ai;
  }
  assert.deepEqual(ais,{xinghe:'balanced',chenxiao:'growth',yuandong:'price',beichen:'technology'});
  assert.equal(npc(s,'beichen').productStrategy,'platform','北辰显式产品策略不得被季度 AI 覆盖');
}

// 通过市场的新品调度入口选品：北辰在 1995 年必须得到当年真实可用的游戏产品。
{
  const s=fixture(1995,3),release=s.market.npcReleases.find(x=>x.id==='NR-beichen-3');
  assert(release,'1995 年第 3 月应由北辰发起新品');
  assert.equal(release.archetypeId,'pcgame');
  assert.equal(release.productName,'北辰国产单机游戏');
  const eraProduct=HistoryGame.product(release.archetypeId);
  assert(eraProduct,'新品必须对应历史产品库中的真实产品');
  assert.equal(eraProduct.type,'game','平台型选品必须真实落到游戏产品');
  assert.equal(eraProduct.from,1995);
  assert(HistoryGame.isAvailable(eraProduct,1995),'选品必须符合目标时代');
}

// 强制新品到期且已用过延期机会，排除随机延期；同一企业只改变产品策略。
function releaseQuality(strategyId){
  const s=fixture(),c=npc(s,'xinghe'),ai=c.ai;
  c.productStrategy=strategyId;c.awareness=50;c.techLicense=0;
  const id='NR-QUALITY-'+strategyId;
  s.market.npcReleases=[{id,npcId:c.id,npc:c.name,productName:'星河兼容个人电脑',category:'个人电脑',archetypeId:'pc',productType:'hardware',availableFrom:1984,announcedMonth:0,targetMonth:1,status:'announced',updatedMonth:0,delayCount:1}];
  MarketGame.settleMonth(s);
  const release=s.market.npcReleases.find(x=>x.id===id);
  assert.equal(release.status,'released');
  assert.equal(release.productStrategy,strategyId);
  assert.equal(c.ai,ai,'新品月结不得改写季度竞争 AI');
  return release.quality;
}
{
  const qualities=Object.fromEntries(Object.keys(strategyNames).map(id=>[id,releaseQuality(id)]));
  assert.deepEqual(qualities,{technology:81,channel:75,value:72,platform:77},'发布品质必须包含各策略修正，而非只有基础分');
  assert(qualities.technology>qualities.channel&&qualities.channel>qualities.value);
}

// 固定同一产品、同一季度决策和经营状态，观察实际月结写回的售价与产能。
function competitorSettlement(strategyId){
  const s=fixture(),c=npc(s,'xinghe'),ai=c.ai;
  c.productStrategy=strategyId;c.awareness=50;c.techLicense=0;c.asset=1000000;c.share=20;
  c.decision={id:'fixed',name:'固定经营',reason:'专项测试',effect:'',sales:1,price:1,margin:1,target:0,cost:0};c.decisionMonth=s.months;
  c.stockModel='per-product';c.inventory=0;c.inventoryCost=0;delete c.channel;
  s.market.npcReleases=[{id:'NR-SETTLE-'+strategyId,npcId:c.id,npc:c.name,productName:'星河兼容个人电脑',category:'个人电脑',archetypeId:'pc',productType:'hardware',availableFrom:1984,status:'released',releaseMonth:0,releasedYear:1984,quality:75,productStrategy:strategyId,inventory:0,inventoryCost:0,salesHistory:[]}];
  MarketGame.settleCompetitors(s,[]);
  const release=s.market.npcReleases.find(x=>x.id==='NR-SETTLE-'+strategyId);
  assert.equal(c.ai,ai,'竞争月结不得改写季度竞争 AI');
  return {price:release.lastPrice,capacity:c.productionCapacity,produced:c.monthlyProduced};
}
{
  const expectedPrices={technology:5800,channel:5400,value:4500,platform:5400};
  const results=Object.fromEntries(Object.keys(strategyNames).map(id=>[id,competitorSettlement(id)]));
  for(const id of Object.keys(strategyNames))assert.equal(results[id].price,expectedPrices[id],id+' 实际定价必须使用策略系数');
  assert(Number.isInteger(results.channel.capacity)&&results.channel.capacity>0,'渠道型必须产生真实月结备货容量');
  assert(Number.isInteger(results.technology.capacity)&&results.technology.capacity>0,'技术型必须产生真实月结备货容量');
  assert(results.channel.capacity>results.technology.capacity,'相同状态下渠道型备货容量必须高于技术型');
  assert(results.channel.produced>0&&results.technology.produced>0,'产能必须进入真实生产结算');
}

// 连续实际月结观察调度记录：技术型每 8 个月、渠道型每 5 个月发起新品。
{
  const s=fixture(1984,0),aiBefore=Object.fromEntries(s.market.competitors.map(c=>[c.id,c.ai]));
  for(let month=0;month<=32;month++){MarketGame.settleMonth(s);if(month<32)advanceMonth(s)}
  const announcedMonths=id=>s.market.npcReleases.filter(x=>x.npcId===id&&Number.isInteger(x.announcedMonth)).map(x=>x.announcedMonth).sort((a,b)=>a-b);
  assert.deepEqual(announcedMonths('xinghe'),[0,8,16,24,32],'技术型真实发布间隔');
  assert.deepEqual(announcedMonths('chenxiao'),[4,9,14,19,24,29],'渠道型真实发布间隔');
  assert.deepEqual(Object.fromEntries(s.market.competitors.map(c=>[c.id,c.ai])),aiBefore,'连续月结不得改变季度 AI 类型');
}

console.log('NPC PRODUCT STRATEGY PASS · 四类策略 / 平台时代选品 / 新品品质 / 策略定价 / 发布间隔与备货容量');
