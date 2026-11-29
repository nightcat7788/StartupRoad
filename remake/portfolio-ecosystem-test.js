const assert=require('node:assert/strict');
global.window=global;
require('./progression.js');require('./history.js');require('./report.js');require('./estate.js');require('./talent.js');require('./company.js');require('./operations.js');require('./market.js');

function fixture(products){
  const s={year:2025,month:6,months:497,cash:1000000,operations:{products:products||[]},report:{chronicle:[]}};
  CompanyGame.ensure(s);MarketGame.ensure(s);return s;
}
function product(id,type,extra){return Object.assign({id:id,name:id+' 产品',type:type,typeName:'测试产品',status:'active',score:80,review:{total:32},price:1000,inventory:20,sold:0,revenue:0,defects:0,releasedYear:2020,salesHistory:[]},extra||{})}

// 主机与游戏共用同一份真实销量，装机量和游戏需求加成必须可解释。
{
  const consoleProduct=product('CON','hardware-game',{name:'星河主机',ownConsole:{registered:true,since:2020},sold:6000});
  const game=product('G1','game-gameconsole',{name:'首发游戏',ecosystem:{kind:'own_console',id:'CON'},sold:1000,score:86});
  const other=product('G2','game-gameconsole',{name:'其他平台游戏',sold:9000});
  const s=fixture([consoleProduct,game,other]),before=JSON.stringify(s);
  const host=OperationsGame.consoleEcosystem(s,consoleProduct);
  assert(host&&host.kind==='console');assert.equal(host.installBase,7200);assert.equal(host.consoleSold,6000);assert.equal(host.attachedSales,1000);assert.equal(host.attachContribution,1200);assert.equal(host.attachedGames.length,1);assert.equal(host.nextThreshold,20000);assert.equal(host.nextBoost,1.3);assert(!host.needsGames);
  const bound=OperationsGame.consoleEcosystem(s,game);
  assert(bound&&bound.kind==='game');assert.equal(bound.boost,1.15);assert.equal(bound.console.id,'CON');assert.equal(bound.attachedGames.length,1);
  assert.equal(OperationsGame.consoleEcosystem(s,other),null,'未绑定自有主机的游戏不显示伪造生态');
  assert.equal(JSON.stringify(s),before,'生态解释必须只读');
}

// 缺少首发阵容的主机形成非强制组合建议。
{
  const host=product('C0','hardware-game',{name:'新主机',ownConsole:{registered:true,since:2025},sold:100});
  const s=fixture([host]),eco=OperationsGame.consoleEcosystem(s,host),guide=OperationsGame.productPortfolioGuidance(s);
  assert(eco.needsGames&&eco.installBase===100&&eco.attachedGames.length===0);assert(guide.items.some(x=>x.id==='console-lineup'&&x.detail.includes('新主机')));
}

// 现金牛过多且没有成长品时提示结构问题；待处理品只作观察，不进入经营待办。
{
  const a=product('A','software',{sold:500,releasedYear:2020}),b=product('B','software',{sold:600,releasedYear:2021});
  const s=fixture([a,b]),guide=OperationsGame.productPortfolioGuidance(s);
  assert.equal(guide.activeCount,2);assert.equal(guide.counts.cashcow,2);assert(guide.items.some(x=>x.id==='cashcow-heavy'&&x.detail.includes('成长')));
  assert(guide.items.every(x=>x.action&&x.actionLabel),'建议必须提供既有页面跳转');
}
assert.deepEqual(OperationsGame.productPortfolioGuidance(fixture()).items,[],'没有产品时不制造组合焦虑');

console.log('PORTFOLIO ECOSYSTEM PASS · 真实装机 / 兼容阵容 / 需求阈值 / 非强制组合建议 / 只读存档');
