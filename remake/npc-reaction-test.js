const assert=require('node:assert/strict');
global.window=global;
require('./progression.js');require('./history.js');require('./report.js');require('./estate.js');require('./talent.js');require('./company.js');require('./operations.js');require('./market.js');
function fixture(){
  const s={year:1984,month:1,months:0,cash:1000000,rep:30,operations:{products:[],history:[]},report:{chronicle:[],months:[]}};
  CompanyGame.ensure(s);s.companyFinance.safetyCash=0;MarketGame.npcState(s);return s;
}
function own(extra){return Object.assign({id:'P1',name:'玩家畅销电脑',type:'hardware-pc',typeName:'个人电脑',status:'active',score:82,price:3000,inventory:100,sold:20,salesHistory:[{date:'1984年1月',qty:20,revenue:60000}]},extra||{})}

// 没有真实销量时，不得伪造针对性反应。
{
  const s=fixture();for(const id of ['xinghe','chenxiao','yuandong','beichen'])assert.equal(MarketGame.npcReactionPreview(s,id),null);
}

// 四类策略读取同一份真实产品记录，但只在各自条件下响应。
{
  const s=fixture();s.operations.products=[own()];
  const before=JSON.stringify(s),tech=MarketGame.npcReactionPreview(s,'xinghe'),value=MarketGame.npcReactionPreview(s,'yuandong');
  assert(tech&&tech.kind==='quality_response'&&tech.playerProductName==='玩家畅销电脑');assert(value&&value.kind==='volume_response');
  assert.equal(MarketGame.npcReactionPreview(s,'chenxiao'),null,'库存充足时渠道型不抢缺货窗口');assert.equal(MarketGame.npcReactionPreview(s,'beichen'),null,'平台型不把普通电脑误当游戏生态');
  assert.equal(JSON.stringify(s),before,'反应预览必须只读');
  s.operations.products[0].inventory=10;assert.equal(MarketGame.npcReactionPreview(s,'chenxiao').kind,'stock_response');
  s.operations.products.push(own({id:'G1',name:'玩家主机游戏',type:'game-gameconsole',typeName:'电子游戏',sold:60,salesHistory:[{date:'1984年1月',qty:60,revenue:60000}]}));
  assert.equal(MarketGame.npcReactionPreview(s,'beichen').playerProductId,'G1');
}

// 实际月结产生带反应来源的真实 NPC 预告，并按玩家品类选择时代产品。
{
  const s=fixture();s.operations.products=[own()];s.year=1984;s.month=9;s.months=8;s.market.npcReleases=s.market.npcReleases.filter(x=>x.status==='released');
  MarketGame.settleMonth(s);
  const release=s.market.npcReleases.find(x=>x.id==='NR-xinghe-8');
  assert(release&&release.status==='announced');assert.equal(release.reaction.playerProductId,'P1');assert.equal(release.category,'个人电脑');assert(release.archetypeId,'反应产品必须对应真实时代原型');
}

// 玩家可见品类与历史品类不同时，仍须按真实技术轨和平台选择同类游戏。
{
  const s=fixture();s.operations.products=[own({id:'GAME',name:'商业大亨',type:'game-pc',typeName:'电脑游戏',platform:'desktop'})];
  const reaction=MarketGame.npcReactionPreview(s,'yuandong'),picked=HistoryGame.npcProduct(1984,'yuandong',23,'value',reaction);
  assert(reaction&&reaction.productType==='game-pc');assert.equal(picked.type,'game');assert.equal(picked.category,'电子游戏');
}

console.log('NPC REACTION PASS · 真实销量门槛 / 四类反应 / 只读预览 / 同类实体预告');
