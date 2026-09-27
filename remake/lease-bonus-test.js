const assert=require('node:assert/strict');
const fs=require('fs');
global.window=global;
require('./history.js');
require('./operations.js');
require('./talent.js');
require('./report.js');
require('./market.js');
require('./company.js');
require('./estate.js');

// ── 物业租赁三档增益的唯一数据源 ────────────────────────────────────
// 历史问题：办公 +10% / 研发 +15% / 销售 +20% 曾在 company.js、operations.js、market.js
// 各内联实现一遍，系数硬编码；EstateGame.leaseDefs[type].bonus 改了不生效，
// EstateGame.leaseBonus 则是一份没人调用的副本，只被既有测试"照亮"着所以一直没暴露。
// 2026-09-29 反向统一：三处改调 leaseBonus，系数只保留在 leaseDefs 一处。
// 本测试用「改 leaseDefs 必须改变三个消费端」证明统一是真的，而不是仅仅删掉了表达式。

// ① 静态护栏：三个模块里不得再出现内联的租赁增益表达式。
for(const [file,bad] of [
  ['company.js',/type==='office'&&!x\.arrears/],
  ['market.js',/type==='retail'&&!x\.arrears/],
  ['operations.js',/type==='rnd'&&!x\.arrears/]
]){
  const src=fs.readFileSync(__dirname+'/'+file,'utf8');
  assert.ok(!bad.test(src),file+' 仍有内联的租赁增益表达式，系数会再次分叉');
  assert.ok(/EstateGame\.leaseBonus\(state,'(office|retail|rnd)'\)/.test(src),file+' 未调用 EstateGame.leaseBonus');
}
// ② leaseBonus 必须是纯读：被月结预览调用时不能补写默认字段。
{
  const probe={year:2000,month:1,cash:0};
  assert.equal(EstateGame.leaseBonus(probe,'office'),0);
  assert.equal(probe.estate,undefined,'leaseBonus 不得隐式创建 estate（会破坏纯读预览）');
}

function baseState(){
  const s={year:2000,month:1,months:0,cash:1000000,rep:30,ability:70};
  EstateGame.ensure(s);CompanyGame.ensure(s);TalentGame.ensure(s);
  return s;
}
function withLeases(types){
  const s=baseState();
  s.estate.leases=types.map(function(t,i){return {id:'L'+i+'-'+t,type:t,deposit:100000,rent:12000,monthsHeld:0,arrears:0}});
  return s;
}
function atBonus(type,bonus,fn){
  const old=EstateGame.leaseDefs[type].bonus;
  EstateGame.leaseDefs[type].bonus=bonus;
  try{return fn()} finally{EstateGame.leaseDefs[type].bonus=old}
}

// ③ 办公增益：办公效率必须随 leaseDefs.office.bonus 变化。
{
  const leased=withLeases(['office']);
  assert.equal(CompanyGame.officeEfficiency(withLeases([])),1,'无租赁时办公效率为基准 1');
  assert.ok(Math.abs(CompanyGame.officeEfficiency(leased)-1.1)<1e-9,'默认系数下办公效率应为 1.10');
  assert.ok(Math.abs(atBonus('office',.5,()=>CompanyGame.officeEfficiency(leased))-1.5)<1e-9,'改 leaseDefs.office.bonus 必须改变办公效率');
  assert.ok(Math.abs(atBonus('office',0,()=>CompanyGame.officeEfficiency(leased))-1)<1e-9,'系数归零则增益消失');
  // 欠租合同不贡献增益：这是租约的代价载体，不能因为改了调用方式而丢失。
  const arrears=withLeases(['office']);arrears.estate.leases[0].arrears=2;
  assert.equal(CompanyGame.officeEfficiency(arrears),1,'欠租合同的增益必须暂停');
  assert.ok(Math.abs(CompanyGame.officeEfficiency(withLeases(['office','office']))-1.2)<1e-9,'多份合同线性叠加');
}

// ④ 销售增益：门店需求因子必须随 leaseDefs.retail.bonus 变化。
{
  const leased=withLeases(['retail']);OperationsGame.ensure(leased);MarketGame.ensure(leased);
  const plain=withLeases([]);OperationsGame.ensure(plain);MarketGame.ensure(plain);
  const demand=function(s){return MarketGame.storeDemandFactor(s,50)};
  const base=demand(plain),withLease=demand(leased);
  assert.ok(withLease>base,'租赁销售物业应提升门店需求');
  assert.ok(Math.abs(withLease/base-1.2)<1e-6,'默认系数下零售增益应为 ×1.20');
  assert.ok(Math.abs(atBonus('retail',.5,()=>demand(leased))/base-1.5)<1e-6,'改 leaseDefs.retail.bonus 必须改变门店需求');
  assert.ok(Math.abs(atBonus('retail',0,()=>demand(leased))/base-1)<1e-6,'系数归零则增益消失');
  const arrears=withLeases(['retail']);OperationsGame.ensure(arrears);MarketGame.ensure(arrears);
  arrears.estate.leases[0].arrears=1;
  assert.ok(Math.abs(demand(arrears)/base-1)<1e-6,'欠租合同的销售增益必须暂停');
}

// ⑤ 研发增益：自研月进度必须随 leaseDefs.rnd.bonus 变化。
// 用固定编制的团队而非招募（招募走随机数，会让两次运行不可比）。
function researchProgress(bonus){
  return atBonus('rnd',bonus,function(){
    const s={year:1984,month:1,months:0,cash:500000,ability:70,rep:20};
    EstateGame.ensure(s);TalentGame.ensure(s);
    s.estate.leases=[{id:'L-rnd',type:'rnd',deposit:100000,rent:12000,monthsHeld:0,arrears:0}];
    s.talent.employees=[1,2,3].map(function(i){return {id:'RD'+i,name:'研发'+i,dept:'研发部',role:'工程师',ability:80,morale:80,salary:3000,level:1,history:[]}});
    OperationsGame.ensure(s);CompanyGame.ensure(s);
    assert(OperationsGame.startProduct(s,'租赁增益核验','software').ok);
    OperationsGame.settleMonth(s);
    return s.operations.project.progress;
  });
}
{
  const zero=researchProgress(0),normal=researchProgress(.15),high=researchProgress(.5);
  assert.ok(zero>0,'基准进度必须大于 0，否则增益对比无意义');
  assert.ok(high>normal&&normal>zero,'研发进度必须随 leaseDefs.rnd.bonus 单调上升（0/15%/50% → '+zero+'/'+normal+'/'+high+'）');
}

console.log('LEASE BONUS UNIFY PASS · 办公/研发/销售三档增益统一到 leaseDefs，改系数即在三个消费端生效');
