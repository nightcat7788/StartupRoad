// 办公租约到期机制回归（2026-09-27）：
// 旧逻辑只有"效率掉到 0.82"，招聘/接项目/立项全部照常，且到期前三个月完全没有提示，
// 玩家拖着不续租几乎没有代价。现在到期即进入"按月续住"（效率降 + 声望 -1/月 + 月结预警），
// 一旦欠租升级为"无址经营"（冻结扩张）。
// 判据刻意是「到期 + 欠租」而非「到期」：只按到期冻结会让现金流紧张的自研路线掉进
// 死亡螺旋（长局存活 14/24 → 11/24，死的是软件自研三条线），属误伤，故以欠租为界。
const assert=require('node:assert/strict');
global.window=global;
require('./estate.js');
require('./operations.js');
require('./company.js');
require('./talent.js');

function mk(over){
  var state=Object.assign({year:1984,month:1,months:1,cash:500000,rep:30,
    estate:{lots:[],leases:[]},operations:{products:[],orders:[],inventory:{chip:0,display:0,media:0}},
    market:{agencies:[],orders:[],tickets:[],maintenanceJobs:[]},
    talent:{employees:[],candidates:[]}},over||{});
  CompanyGame.ensure(state);EstateGame.ensure(state);TalentGame.ensure(state);OperationsGame.ensure(state);
  return state;
}
function expire(s){s.companyFinance.office.monthsLeft=0;s.companyFinance.office.expiryNotified=false;return s}

// 1. 到期前 3 个月 / 1 个月各预警一次（旧逻辑完全没有）
{
  const s=mk();s.companyFinance.office.monthsLeft=4;
  const seen=[];
  for(let i=0;i<4;i++){const n=CompanyGame.settleMonth(s)||[];n.filter(x=>/租约还剩/.test(x)).forEach(x=>seen.push(x));s.cash=500000}
  assert.equal(seen.length,2,'剩 3 个月与剩 1 个月各预警一次，实际 '+seen.length);
  assert.match(seen[0],/剩 3 个月/);assert.match(seen[1],/剩 1 个月/);
  assert.match(seen[0],/无址经营/,'预警要说明后果，实际：'+seen[0]);
}

// 2. 到期但付得起租金 = 按月续住：不冻结，但声望 -1/月、效率下降、失效月数累加
{
  const s=expire(mk());
  const repBefore=s.rep;
  CompanyGame.settleMonth(s);
  assert.equal(CompanyGame.officeLeaseBlocked(s),'','仍在按月付租 → 不冻结扩张');
  assert.equal(s.companyFinance.office.arrears,0);
  assert.equal(s.rep,repBefore-1,'到期首月声望 -1（拖着不处理要有持续代价）');
  assert.equal(s.companyFinance.office.expiredMonths,1);
  assert.ok(CompanyGame.officeEfficiency(s)<1,'到期后办公效率必须低于 1');
  CompanyGame.settleMonth(s);
  assert.equal(s.rep,repBefore-2,'第二个月继续 -1');
  assert.equal(CompanyGame.officeLeaseBlocked(s),'','仍付得起租 → 仍不冻结');
  // 2026-09-27 ocr 审查修复：欠租 + 到期叠加月声望不得双扣（同月上限 -1）。
  const s2=expire(mk());
  s2.cash=0;s2.companyFinance.office.arrears=2;
  const rep2=s2.rep;
  CompanyGame.settleMonth(s2);
  assert.equal(s2.companyFinance.office.arrears>0,true,'欠租仍在');
  assert.equal(s2.companyFinance.office.monthsLeft,0,'已到期');
  assert.equal(s2.rep,rep2-1,'欠租+到期叠加月声望只扣 1（曾双扣，rep 50→48）');
}

// 3. 到期 + 欠租 = 无址经营：冻结招聘 / 新商业项目 / 新自研立项
{
  const s=expire(mk());
  s.cash=0;CompanyGame.settleMonth(s);
  assert.equal(s.companyFinance.office.arrears,1,'现金不足 → 记欠租');
  const block=CompanyGame.officeLeaseBlocked(s);
  assert.ok(block,'到期且欠租必须判定为无址经营');
  assert.match(block,/欠租/);
  // 招聘
  assert.equal(TalentGame.recruitmentStatus(s).mode,'lease','招聘状态应为 lease（无址经营）');
  // 关键：这里必须把现金补回充足，否则 hire 会被"现金不足"挡下，
  // 断言 ok===false 就与租约防线无关——删掉防线测试照样通过（2026-09-27 反向验证 D 踩过）。
  // 欠租是 office.arrears 字段，补现金不会清掉它，租约防线仍是唯一拒绝原因。
  s.cash=500000;
  assert.ok(CompanyGame.officeLeaseBlocked(s),'补现金不应清掉欠租判定');
  s.talent.candidates=[{id:'C1',name:'张三',dept:'研发部',role:'工程师',talent:'网络协议',ability:60,morale:70,salary:6000}];
  var h=TalentGame.hire(s,'C1');
  assert.equal(h.ok,false,'无址经营时录用必须被拒（引擎侧，防绕过 UI）');
  assert.match(h.message,/无址经营/,'拒绝原因必须是无址经营，实际：'+h.message);
  var ho=TalentGame.hireOrdinary(s,'研发部');
  assert.equal(ho.ok,false,'普通招聘同样被拒');
  assert.match(ho.message,/无址经营/,'普通招聘拒绝原因必须是无址经营，实际：'+ho.message);
  // 新商业项目
  const offers=OperationsGame.commercialProjectOffers(s);
  assert.ok(offers.length,'应有可评估的项目机会');
  const q=OperationsGame.commercialProjectPreview(s,offers[0].id);
  assert.equal(q.ok,false,'无址经营时不得承接新商业项目');
  assert.match(q.message,/无址经营/);
  // 新自研立项
  const ps=OperationsGame.productStartPreview(s,'测试产品','software',{platform:'desktop'});
  assert.equal(ps.ok,false,'无址经营时不得立项新自研');
  assert.match(ps.message,/无址经营/);
}

// 4. 补缴欠租后立即恢复（机制必须可逆且解法明确）
{
  const s=expire(mk());s.cash=0;CompanyGame.settleMonth(s);
  assert.ok(CompanyGame.officeLeaseBlocked(s));
  s.cash=500000;CompanyGame.settleMonth(s);
  assert.equal(s.companyFinance.office.arrears,0,'补缴后欠租清零');
  assert.equal(CompanyGame.officeLeaseBlocked(s),'','补缴后解除无址经营');
  assert.notEqual(TalentGame.recruitmentStatus(s).mode,'lease','招聘恢复');
}

// 5. 续租后完全恢复
{
  const s=expire(mk());s.cash=500000;CompanyGame.settleMonth(s);
  assert.equal(CompanyGame.renewOffice(s).ok,true);
  assert.equal(s.companyFinance.office.monthsLeft,12);
  assert.equal(CompanyGame.officeLeaseBlocked(s),'');
  assert.equal(CompanyGame.officeEfficiency(s),1,'续租后效率恢复 1.0');
}

// 6. 自有总部（免租）与搬迁进行中都不算无址——不能被新机制误伤
{
  const s=mk();
  s.estate.lots.push({id:'A-01',owner:'player',ownerName:'本公司',use:'hq',floors:1,
    units:[{floor:1,type:'office',selfUse:true}],ads:[],style:'glass',condition:100});
  EstateGame.ensure(s);s.estate.lots[0].units.forEach(u=>{u.selfUse=true});
  CompanyGame.scheduleOfficeMove(s,'owned');CompanyGame.settleMonth(s);CompanyGame.settleMonth(s);
  assert.equal(s.companyFinance.office.plan,'owned');
  assert.equal(s.companyFinance.office.monthsLeft,0);
  assert.equal(CompanyGame.officeLeaseBlocked(s),'','自有总部没有租约，不算无址');
  CompanyGame.settleMonth(s);CompanyGame.settleMonth(s);
  assert.equal(CompanyGame.officeLeaseBlocked(s),'','自有总部连跑数月仍不受影响');
}
{
  const s=mk();s.cash=500000;
  CompanyGame.scheduleOfficeMove(s,'growth');
  s.companyFinance.office.monthsLeft=0;
  assert.equal(CompanyGame.officeLeaseBlocked(s),'','搬迁进行中不算无址');
}

console.log('OFFICE-LEASE PASS · 到期预警 / 按月续住代价 / 欠租即冻结扩张 / 可逆恢复 / 自有总部不误伤');
