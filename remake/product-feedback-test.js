const assert=require('node:assert/strict');
global.window=global;
require('./progression.js');require('./history.js');require('./report.js');require('./estate.js');require('./talent.js');require('./company.js');require('./operations.js');require('./market.js');

const state={year:2025,month:1,months:492,cash:1000000,operations:{products:[]},report:{chronicle:[]}};
CompanyGame.ensure(state);
function role(p){return OperationsGame.productRole(state,p).id}
assert.equal(role({status:'retired'}),'archive','退市优先归档');
assert.equal(role({status:'active',techDebt:70}),'action','高技术债需要处理');
assert.equal(role({status:'active',inventory:100,salesHistory:[]}),'action','高库存需要处理');
assert.equal(role({status:'active',ecosystem:{kind:'own_console'}}),'ecosystem','生态产品识别');
assert.equal(role({status:'active',launchDemandMonths:2}),'growth','首发成长产品识别');
assert.equal(role({status:'active',conceptScore:80,sold:10,releasedYear:2020}),'explore','高评分低销量是探索品');
assert.equal(role({status:'active',sold:100,defects:2,releasedYear:2020}),'cashcow','稳定销量是现金牛');
assert.equal(role({status:'active',releasedYear:2020}),'watch','普通产品进入观察期');

// 谱系支持真实续作，也要在损坏循环数据上有限返回。
const parent={id:'P1',name:'初代',parentId:null},child={id:'P2',name:'续作',parentId:'P1'},grandchild={id:'P3',name:'下一代',parentId:'P2'};
state.operations.products=[parent,child,grandchild];
const family=OperationsGame.productFamily(state,'P2');
assert.deepEqual(family.parents.map(x=>x.id),['P1']);assert.deepEqual(family.children.map(x=>x.id),['P3']);assert.equal(family.root.id,'P1');
const loopA={id:'A',name:'循环 A',parentId:'B'},loopB={id:'B',name:'循环 B',parentId:'A'};state.operations.products=[loopA,loopB];
const loop=OperationsGame.productFamily(state,'A');assert(loop.loopSafe&&loop.parents.length===2,'损坏谱系应在已有两个节点后停止，不得无限循环');

// 竞品比较只使用当前在售、同品类的真实 NPC 产品。
state.operations.products=[];
const own={id:'OWN',name:'我方电脑',typeName:'个人电脑',score:60,price:2000,salesHistory:[{qty:5,revenue:10000}],status:'active'};state.operations.products.push(own);
MarketGame.npcState(state).npcReleases=[{id:'R1',npcId:'xinghe',npc:'星河电子',productName:'星河兼容机',category:'个人电脑',status:'released',quality:80,lastPrice:1500,salesHistory:[{qty:20,revenue:30000}]}];
const before=JSON.stringify(state),guide=OperationsGame.competitionGuidance(state,own);
assert(guide.hasRival&&guide.rivalId==='R1');assert(guide.reason.includes('品质')&&guide.reason.includes('价格')&&guide.reason.includes('销量'));assert(guide.recommendation.includes('品质'));
assert.equal(JSON.stringify(state),before,'竞争查询不得改写已有存档');
const noRival=OperationsGame.competitionGuidance(state,{...own,typeName:'完全不同的品类'});assert(!noRival.hasRival&&noRival.reason.includes('没有'),'无同类竞品不得虚构');

console.log('PRODUCT FEEDBACK PASS · 产品角色 / 谱系防循环 / 真实竞品比较 / 只读存档');
