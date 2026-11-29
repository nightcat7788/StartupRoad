const assert=require('node:assert/strict');
global.window=global;
require('./progression.js');
require('./history.js');
require('./report.js');
require('./estate.js');
require('./talent.js');
require('./company.js');
require('./operations.js');

const options={type:'game-pc',theme:'strategy',content:'fantasy',platform:'desktop'};
const conceptOptions={theme:'strategy',content:'fantasy',route:'balanced',audience:'consumer',platform:'desktop'};
function product(id,overrides){return Object.assign({id:id,type:'game-pc',theme:'strategy',content:'fantasy',platform:'desktop',released:'2000年1月'},overrides||{})}
function freshness(state,extra,excludeId){return OperationsGame.gameFreshness(state,Object.assign({},options,extra||{}),excludeId)}

const empty={year:2000,month:1,months:192,operations:{products:[]}};
const nonGame=OperationsGame.gameFreshness(empty,{type:'software',theme:'documents',platform:'desktop'});
assert.deepEqual(nonGame,{applies:false,count:0,factor:1,windowMonths:24,reason:'仅游戏产品适用组合新鲜感'},'非游戏不适用新鲜感');
const nonGameConcept=OperationsGame.conceptPreview('software',{theme:'documents',route:'balanced',audience:'business',platform:'desktop'},2000,empty);
assert.equal(nonGameConcept.freshness.applies,false);
assert.equal(nonGameConcept.demandMultiplier,nonGameConcept.baseDemandMultiplier,'非游戏需求不受新鲜感影响');
assert.equal(freshness(empty,{type:'game-gameconsole'}).applies,true,'游戏机游戏同样适用');

const first=OperationsGame.conceptPreview('game-pc',conceptOptions,2000,empty);
assert.equal(first.freshness.count,0,'首次没有相同组合');
assert.equal(first.freshness.factor,1);
assert.equal(first.demandMultiplier,first.baseDemandMultiplier);
assert.equal(first.baseDemandMultiplier,OperationsGame.conceptPreview('game-pc',conceptOptions,2000).baseDemandMultiplier,'基础需求公式保持不变');

const counting={year:2000,month:1,months:192,operations:{products:[]}};
const expected=[1,.9,.78,.65,.65];
for(let count=0;count<=4;count++){
  const result=freshness(counting);
  assert.equal(result.count,count);
  assert.equal(result.factor,expected[count]);
  assert.equal(result.windowMonths,24);
  assert.match(result.reason,count?new RegExp('已有 '+count+' 款相同组合'):/没有相同组合/);
  const preview=OperationsGame.conceptPreview('game-pc',conceptOptions,2000,counting);
  assert.equal(preview.freshness.count,count);
  assert.equal(preview.baseDemandMultiplier,first.baseDemandMultiplier,'新鲜感不改变基础需求');
  assert.equal(preview.demandMultiplier,Math.round(first.baseDemandMultiplier*expected[count]*100)/100,'最终需求按档位折减并保留两位小数');
  assert.equal(preview.score,first.score,'新鲜感不改变组合评分');
  assert.equal(preview.cost,first.cost,'新鲜感不改变成本');
  assert.equal(preview.marketFit,first.marketFit,'新鲜感不改变品质或契合');
  assert.deepEqual(preview.effects,first.effects,'新鲜感不改变研发品质效果');
  if(count<4)counting.operations.products.push(product('P-'+count,{released:'1999年12月'}));
}

for(const different of [
  product('DIFFERENT-CONTENT',{content:'history'}),
  product('DIFFERENT-PLATFORM',{platform:'arcade'}),
  product('DIFFERENT-THEME',{theme:'action'}),
  product('DIFFERENT-LINE',{type:'hardware-pc',theme:'office'})
]){
  const state={year:2000,month:1,months:192,operations:{products:[different]}};
  assert.equal(freshness(state).count,0,'不同产品线、类型、内容或平台不计入相同组合');
}
const crossTrack={year:2000,month:1,months:192,operations:{products:[product('CONSOLE-GAME',{type:'game-gameconsole'})]}};
assert.equal(freshness(crossTrack).count,1,'同一游戏产品线按真实组合计数，不额外要求内部赛道相同');

const dates={year:2000,month:1,months:192,operations:{products:[
  product('24-MONTHS-AGO',{released:'1998年1月'}),
  product('23-MONTHS-AGO',{released:'1998年2月'}),
  product('FUTURE-MONTH',{released:'2000年2月'}),
  product('FUTURE-YEAR',{released:'2001年1月'}),
  product('UNKNOWN-DATE',{released:''})
]}};
assert.equal(freshness(dates).count,1,'仅过去24个月内的发布计数，未来和未知日期忽略');
const yearOnly={year:2000,month:12,months:203,operations:{products:[
  product('YEAR-ONLY',{released:'',releasedYear:2000}),
  product('YEAR-ONLY-EXPIRED',{released:'',releasedYear:1998}),
  product('YEAR-ONLY-FUTURE',{released:'',releasedYear:2001})
]}};
assert.equal(freshness(yearOnly).count,1,'releasedYear 旧档按已知年份和一月计算，超过24个月及未来年份不计');

const excluded={year:2000,month:1,months:192,operations:{products:[product('SELF'),product('OTHER')]}};
assert.equal(freshness(excluded,null,'SELF').count,1,'excludeId 排除自身');
assert.equal(freshness(excluded,null,'MISSING').count,2,'不存在的 excludeId 不影响真实计数');

const legacyProduct=product('LEGACY',{type:'game',released:'1999年12月'});
delete legacyProduct.content;
delete legacyProduct.platform;
const legacy={year:2000,month:1,months:192,operations:{products:[legacyProduct]}};
const legacyBefore=JSON.stringify(legacy);
assert.equal(freshness(legacy).count,1,'旧档缺失字段时按其余已知字段匹配');
assert.equal(Object.prototype.hasOwnProperty.call(legacy.operations.products[0],'content'),false,'计数不得伪造 content 字段');
assert.equal(Object.prototype.hasOwnProperty.call(legacy.operations.products[0],'platform'),false,'计数不得伪造 platform 字段');
assert.equal(JSON.stringify(legacy),legacyBefore,'旧档计数保持只读');

const readOnly=JSON.parse(JSON.stringify(counting));
// 既有赛道经验查询首次会初始化自身档案；先完成该既有初始化，再验证新鲜感调用只读。
OperationsGame.conceptPreview('game-pc',conceptOptions,2000,readOnly);
OperationsGame.conceptPreview('software',{theme:'documents'},2000,readOnly);
const readOnlyBefore=JSON.stringify(readOnly);
OperationsGame.gameFreshness(readOnly,options);
OperationsGame.gameFreshness(readOnly,options,'P-0');
OperationsGame.conceptPreview('game-pc',conceptOptions,2000,readOnly);
OperationsGame.conceptPreview('software',{theme:'documents'},2000,readOnly);
assert.equal(JSON.stringify(readOnly),readOnlyBefore,'新鲜感计数和组合预览均不改写存档');

const flow={year:2000,month:1,months:192,cash:10000000,ability:80};
OperationsGame.ensure(flow);
flow.operations.products.push(product('EXISTING',{released:'1999年12月'}));
const flowPreview=OperationsGame.conceptPreview('game-pc',conceptOptions,2000,flow);
assert.equal(flowPreview.freshness.count,1);
assert.equal(flowPreview.freshness.factor,.9);
const startQuote=OperationsGame.productStartPreview(flow,'新鲜感链路测试','game-pc',conceptOptions);
assert(startQuote.ok,startQuote.message);
assert.equal(startQuote.preview.demandMultiplier,flowPreview.demandMultiplier,'立项预览与组合预览一致');
const started=OperationsGame.startProduct(flow,'新鲜感链路测试','game-pc',conceptOptions);
assert(started.ok,started.message);
assert.equal(flow.operations.project.conceptDemand,flowPreview.demandMultiplier,'立项写入含新鲜感的需求');
flow.operations.project.status='ready';
const released=OperationsGame.release(flow,'quiet');
assert(released.ok,released.message);
assert.equal(released.product.conceptDemand,flowPreview.demandMultiplier,'发布保留立项时的含新鲜感需求');
assert.equal(released.product.conceptScore,flowPreview.score,'发布组合评分不受新鲜感影响');

console.log('GAME FRESHNESS PASS · 非游戏 / 首次 / 四档计数 / 组合维度 / 24个月 / 排除自身 / 旧档只读 / 立项发布一致');
