// 第四档办公方案「自有总部」回归（2026-09-27）：
// 补齐"买楼—自用—迁入—免租"闭环，堵住租约到期只能续租/换租的死路。
// 逐条断言都做过反向验证（改回旧逻辑必失败），见文件末尾 NEGATIVE 注释。
const assert=require('node:assert/strict');
global.window=global;
require('./estate.js');
require('./operations.js');
require('./company.js');

function mk(over){
  var state=Object.assign({year:1984,month:1,months:1,cash:500000,rep:20,
    estate:{lots:[],leases:[]},operations:{products:[],orders:[]},market:{agencies:[]},
    talent:{employees:[{id:'E1',name:'甲',salary:6000,dept:'研发部',level:1,ability:60,morale:70}]}},over||{});
  CompanyGame.ensure(state);EstateGame.ensure(state);
  return state;
}
// 一栋 1 层、设为公司自用的总部楼 → 10 个自有工位
function withHq(state,floors){
  floors=floors||1;
  var units=[];
  for(var i=1;i<=floors;i++)units.push({floor:i,type:'office',selfUse:true});
  state.estate.lots.push({id:'A-01',name:'总部楼',owner:'player',ownerName:'本公司',use:'hq',floors:floors,units:units,ads:[],style:'glass',condition:100});
  EstateGame.ensure(state);
  state.estate.lots[state.estate.lots.length-1].units.forEach(function(u){u.selfUse=true});
  return state;
}

// 1. 未持有自用办公楼层时整档锁定
const lockedState=mk();
assert.equal(CompanyGame.officePlans.owned.own,true,'自有总部方案带 own 标记');
assert.equal(CompanyGame.officeOwnSeats(lockedState),0,'无自用楼层 → 0 自有工位');
assert.equal(CompanyGame.ownedOfficeUnlocked(lockedState),false);
assert.ok(CompanyGame.moveQuote(lockedState,'owned').locked,'未持楼时 quote 应锁定');
assert.equal(CompanyGame.scheduleOfficeMove(lockedState,'owned').ok,false,'未持楼不能迁入自有总部');
assert.match(CompanyGame.scheduleOfficeMove(lockedState,'owned').message,/自用/);
// NEGATIVE：去掉 moveQuote.locked 字段后上面两条会静默放行，玩家可迁入 0 工位楼宇。

// 2. 持楼后解锁，工位来自自有楼层
const hqState=withHq(mk());
assert.equal(CompanyGame.officeOwnSeats(hqState),10,'1 层办公层 = 10 个自有工位');
assert.equal(CompanyGame.ownedOfficeUnlocked(hqState),true);
assert.equal(CompanyGame.officeCapacity(hqState),22,'创业办公室 12 + 自有 10');
assert.equal(CompanyGame.moveQuote(hqState,'owned').seats,10,'迁入后容量 = 自有工位');
assert.equal(CompanyGame.moveQuote(hqState,'owned').locked,'');

// 3. 迁入：免押金、只收搬迁费，2 个月完成
const before=hqState.cash;
assert.equal(CompanyGame.scheduleOfficeMove(hqState,'owned').ok,true);
assert.equal(before-hqState.cash,60000,'迁入自有总部只付搬迁费 6 万（无押金）');
CompanyGame.settleMonth(hqState);
assert.equal(hqState.companyFinance.office.plan,'startup','首月仍在原办公室');
CompanyGame.settleMonth(hqState);
assert.equal(hqState.companyFinance.office.plan,'owned','第二个月完成迁入');
assert.equal(hqState.companyFinance.office.monthsLeft,0,'自有总部没有租约期限');
assert.equal(hqState.companyFinance.office.deposit,0);
assert.equal(CompanyGame.officeCapacity(hqState),10,'迁入后容量只剩自有工位');
assert.match(hqState.companyFinance.office.history[0].text,/免月租/);

// 4. 免租：账单为 0，且不产生现金流水
assert.equal(CompanyGame.officeRentBillable(hqState),0,'自有总部月租 0');
assert.equal(CompanyGame.officeRentDue(hqState),0);
assert.equal(hqState.companyFinance.office.arrears,0);

// 5. 现金为 0 时不能算出 NaN 欠租（除零陷阱），也不能报"尚欠租金"
hqState.cash=0;
const settleNotes=CompanyGame.settleMonth(hqState)||[];
assert.equal(Number.isFinite(hqState.companyFinance.office.arrears),true,'欠租不能是 NaN');
assert.equal(hqState.companyFinance.office.arrears,0,'自有总部不产生欠租');
assert.ok(!settleNotes.some(function(n){return /尚欠租金/.test(n)}),'免租状态不能报办公欠租：'+settleNotes.join(' | '));
// 说明（诚实标注）：此处是**防御性**断言，无法做反向验证——rent=0 时 Math.floor(cash/rent)
// 在 cash=0 下得到 NaN，但 ensure() 的 ['monthsLeft','deposit','rentCreditMonths','arrears']
// 清洗会在下一次 ensure 把它压回 0，且 NaN 走 falsy 分支不会触发声望惩罚，所以旧逻辑不会
// 立刻显性报错。保留 guard 的理由：NaN 会存活到下一次 ensure 之前，污染同月内的预览口径。

// 6. 免租不等于失效：效率保持 1.0，失效计数不增长
assert.equal(CompanyGame.officeEfficiency(hqState),1,'自有总部效率 1.0，不能按"租约到期"降级');
CompanyGame.settleMonth(hqState);
assert.equal(hqState.companyFinance.office.expiredMonths,0,'自有总部不累计失效月数');
assert.equal(CompanyGame.officeEfficiency(hqState),1);
// NEGATIVE：officeEfficiency 不加 own 判断时，monthsLeft=0 → 效率掉到 0.82。

// 7. 免租不可续租（也不会谎报续租成功）
assert.equal(CompanyGame.officeRenewQuote(hqState).own,true);
assert.equal(CompanyGame.officeRenewQuote(hqState).cost,0);
assert.equal(CompanyGame.renewOffice(hqState).ok,false);
assert.match(CompanyGame.renewOffice(hqState).message,/无需续租/);

// 8. 可以再搬回租赁方案：容量恢复 租赁 + 自有
hqState.cash=500000;
const q=CompanyGame.moveQuote(hqState,'growth');
assert.equal(q.seats,34,'成长办公中心 24 + 自有 10');
assert.equal(CompanyGame.scheduleOfficeMove(hqState,'growth').ok,true);
CompanyGame.settleMonth(hqState);CompanyGame.settleMonth(hqState);
assert.equal(hqState.companyFinance.office.plan,'growth');
assert.equal(hqState.companyFinance.office.monthsLeft,12,'搬回租赁后恢复 12 个月租约');
assert.equal(CompanyGame.officeCapacity(hqState),34);
assert.ok(CompanyGame.officeRentBillable(hqState)>0,'搬回租赁后重新产生租金');

// 9. 工位不足时禁止迁入（自有 10 < 在岗 12）
const crowded=mk();withHq(crowded,1);
crowded.talent.employees=[];
for(var i=0;i<12;i++)crowded.talent.employees.push({id:'E'+i,name:'员'+i,salary:6000,dept:'研发部',level:1,ability:60,morale:70});
crowded.cash=500000;
assert.equal(CompanyGame.scheduleOfficeMove(crowded,'owned').ok,false,'工位不足不能迁入');
assert.match(CompanyGame.scheduleOfficeMove(crowded,'owned').message,/工位不足/);
// 加到 2 层（20 工位）后放行
crowded.estate.lots[0].floors=2;
crowded.estate.lots[0].units.push({floor:2,type:'office',selfUse:true});
assert.equal(CompanyGame.officeOwnSeats(crowded),20);
assert.equal(CompanyGame.scheduleOfficeMove(crowded,'owned').ok,true);

// 10. 自有楼层被取消自用后，进行中的搬迁会被拦下（不能迁入 0 工位）
const revoked=mk();withHq(revoked,1);
assert.equal(CompanyGame.scheduleOfficeMove(revoked,'owned').ok,true);
revoked.estate.lots[0].units[0].selfUse=false;
assert.equal(CompanyGame.officeOwnSeats(revoked),0);
assert.ok(CompanyGame.officeMoveBlockReason(revoked),'自有工位归零后搬迁必须暂缓');
assert.match(CompanyGame.officeMoveBlockReason(revoked),/取消搬迁|尚未持有/);
// NEGATIVE：officeMoveBlockReason 不加 q.locked 判断时，0 工位仍会放行（在岗 1 人时靠 seats 检查兜住，
//  但在岗 0 人时会静默迁入 0 工位楼宇）。

// 11. 三档租赁方案不受影响
assert.deepEqual(Object.keys(CompanyGame.officePlans),['startup','growth','campus','owned']);
['startup','growth','campus'].forEach(function(id){
  assert.equal(CompanyGame.officePlans[id].own,undefined,id+' 仍是租赁方案');
  assert.ok(CompanyGame.officePlans[id].rent>0,id+' 仍有月租');
});

console.log('OFFICE-OWNED PASS · 自有总部（免租迁入）11 组断言通过');
