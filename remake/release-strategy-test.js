const assert=require('node:assert/strict');
global.window=global;
require('./progression.js');require('./history.js');require('./report.js');require('./estate.js');require('./talent.js');require('./company.js');require('./operations.js');require('./market.js');
function fixture(){
  const s={year:1984,month:1,months:0,cash:1000000,rep:30,operations:{products:[],history:[]},report:{chronicle:[],months:[]}};
  CompanyGame.ensure(s);s.companyFinance.safetyCash=0;MarketGame.ensure(s);OperationsGame.ensure(s);MarketGame.npcState(s);s.market.npcBaseSeeded=true;s.market.npcReleases=[];return s;
}
function project(extra){return Object.assign({id:'RD-TEST',name:'新品',type:'software',typeName:'基础软件',status:'ready',marketFit:100,tech:80,creative:80,experience:80,completeness:80,defects:0,scopeBudgetRemaining:0,conceptDemand:1,route:'balanced',audience:'business',platform:'desktop',generation:1,parentId:null,extraTests:0,marketDirection:'均衡路线'},extra||{})}
function previous(){return {id:'OLD',name:'前代产品',type:'software',typeName:'基础软件',status:'active',score:75,review:{total:30},price:500,inventory:100,sold:100,revenue:50000,invested:50000,defects:0,marketFit:100,conceptDemand:1,releasedYear:1983,released:'1983年1月',salesHistory:[],lifecycleHistory:[]}}

// 档期由真实公开窗口和品质决定，常规调用保持原基线。
{
  const s=fixture();s.operations.project=project();
  assert.equal(OperationsGame.releasePreview(s,'quiet').launchDemand,100);assert.equal(OperationsGame.releasePreview(s,'quiet','offpeak').launchDemand,96);assert.equal(OperationsGame.releasePreview(s,'quiet','headon').launchDemand,100);
  s.market.npcReleases=[{id:'NR',npcId:'xinghe',npc:'星河电子',productName:'竞品',category:'基础软件',status:'announced',targetMonth:1,updatedMonth:0}];
  assert.equal(OperationsGame.releasePreview(s,'quiet','headon').launchDemand,122);assert.equal(OperationsGame.releasePreview(s,'quiet','offpeak').launchDemand,108);
  s.operations.project=project({tech:40,creative:40,experience:40,completeness:40});assert.equal(OperationsGame.releasePreview(s,'quiet','headon').launchDemand,88,'低品质正面迎战必须有真实代价');
}

// 生态借势必须存在有效绑定；无绑定不能获得加成。
{
  const s=fixture();s.operations.project=project({ecosystem:{kind:'own_console',id:'CON'}});assert.equal(OperationsGame.releasePreview(s,'quiet','ecosystem').launchDemand,95);
  s.operations.products=[{id:'CON',name:'自有主机',type:'hardware-game',status:'active',ownConsole:{registered:true,since:1984},sold:6000,salesHistory:[]}];
  assert.equal(OperationsGame.releasePreview(s,'quiet','ecosystem').launchDemand,112);
}

// 换代预览只读，彻底革新发布后才改变前代真实需求。
{
  const s=fixture(),old=previous();old.price=50000;s.operations.products=[old];s.operations.project=project({parentId:'OLD',generation:2});OperationsGame.ensure(s);
  const before=JSON.stringify(s),compat=OperationsGame.releasePreview(s,'quiet','auto','compat'),innovate=OperationsGame.releasePreview(s,'quiet','auto','innovate');
  assert(compat.transition.applicable&&compat.nextFit===104&&compat.launchDemand===108);assert(innovate.nextFit===108&&innovate.launchDemand===112);assert.equal(JSON.stringify(s),before,'发布预览不得修改产品或存档');
  const demandBefore=MarketGame.channelSaleQuote(s,old,100,1,false).qty,result=OperationsGame.release(s,'quiet','auto','innovate');assert(result.ok,result.message);
  assert.equal(result.product.launchDemand,112);assert.equal(result.product.transitionMode,'innovate');assert.equal(old.transitionDemandFactor,.7);
  const demandAfter=MarketGame.channelSaleQuote(s,old,100,1,false).qty;assert(demandAfter<demandBefore,'前代交接必须进入真实销售需求');assert.equal(MarketGame.demandAttribution(s,old).transition,.7);
  assert(!OperationsGame.release(s,'quiet','auto','innovate').ok,'重复发布不得再次改写前代');
}

// 双代并行保留前代，普通新品与旧档缺省不改变需求。
{
  const s=fixture(),old=previous();s.operations.products=[old];s.operations.project=project({parentId:'OLD',generation:2});
  const result=OperationsGame.release(s,'quiet','auto','parallel');assert(result.ok);assert.equal(result.product.launchDemand,95);assert.equal(old.transitionDemandFactor,undefined);assert.equal(MarketGame.demandAttribution(s,old).transition,1);
  const plain=fixture();plain.operations.project=project();assert(!OperationsGame.releasePreview(plain,'quiet','auto','innovate').transition.applicable,'普通新品不得伪造前代');
}

// 已存在自有主机后，下一代游戏机即使尚未写 parentId 也能选择交接。
{
  const s=fixture();s.operations.products=[{id:'CON',name:'初代主机',type:'hardware-game',status:'active',ownConsole:{registered:true,since:1983},releasedYear:1983,sold:100,salesHistory:[]}];s.operations.project=project({type:'hardware-game',typeName:'游戏主机',parentId:null});
  const q=OperationsGame.releasePreview(s,'quiet','auto','compat');assert(q.transition.applicable&&q.transition.previous.id==='CON'&&q.transition.id==='compat');
}

console.log('RELEASE STRATEGY PASS · 真实档期 / 品质门槛 / 生态借势 / 三种换代 / 前代需求 / 只读与防重复');
