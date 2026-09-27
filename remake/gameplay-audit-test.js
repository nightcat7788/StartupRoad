const assert=require('node:assert/strict');
global.window=global;
for(const m of ['history','progression','report','estate','operations','market','company','talent','system'])require('./'+m+'.js');
function fresh(){const s={version:2,company:'玩法回归',year:1984,month:1,months:0,cash:1000000,rep:20};for(const g of [EstateGame,OperationsGame,MarketGame,CompanyGame,TalentGame,ReportGame,ProgressionGame,SystemGame])g.ensure(s);return s}
const failures=[];
function check(name,fn){try{fn();console.log('PASS',name)}catch(e){failures.push(name);console.error('FAIL',name,e.message)}}
check('欠薪必须补发',()=>{const s=fresh();TalentGame.hireOrdinary(s,'研发部');const wage=TalentGame.payroll(s);s.cash=0;TalentGame.settleMonth(s);s.cash=100000;TalentGame.settleMonth(s);assert.equal(100000-s.cash,wage*2)});
check('市场份额守恒',()=>{const s=fresh();s.market.store.strategy='pause';for(let i=1;i<=120;i++){s.months=i;s.month=i%12+1;s.year=1984+Math.floor(i/12);MarketGame.settleMonth(s)}const total=s.market.share+s.market.competitors.reduce((n,c)=>n+c.share,0);assert(total<=100.01,'份额总和 '+total)});
check('发薪失败成为持久待办',()=>{const s=fresh();TalentGame.hireOrdinary(s,'研发部');s.cash=0;TalentGame.settleMonth(s);assert(SystemGame.messages(s).some(m=>/欠薪|工资待补发/.test(m.title)))});
check('真实流水不凭空分摊工资',()=>{const s=fresh();GameCash.change(s,-5000,'物料采购');const row=ReportGame.recordMonth(s,{year:1984,month:1},{payroll:4800});assert.equal(row.outflow['物料采购'],5000);assert.equal(row.outflow['工资'],undefined);assert.equal(row.transactions.length,1);assert.equal(row.opening+row.net,row.closing)});
check('同月贷款与采购不得净额抵消',()=>{const s=fresh();assert(CompanyGame.borrow(s,50000,6).ok);assert(TalentGame.hireOrdinary(s,'研发部').ok);const fee=TalentGame.ordinaryQuote(s,'研发部').fee,row=ReportGame.recordMonth(s,{year:1984,month:1});assert.equal(row.inflow['银行放款'],50000);assert.equal(row.outflow['招聘'],fee);assert.equal(row.income,50000);assert.equal(row.expense,fee)});
check('离职必须结清欠薪且不可重复领取',()=>{const s=fresh();TalentGame.hireOrdinary(s,'研发部');const e=s.talent.employees[0];s.cash=0;TalentGame.settleMonth(s);const due=e.arrears;s.cash=100000;const q=TalentGame.dismissPreview(s,e.id);assert.equal(q.arrears,due);assert(TalentGame.dismiss(s,e.id).ok);assert.equal(s.cash,100000-q.severance-due);assert(!TalentGame.dismiss(s,e.id).ok)});
check('补发不预支本月工资',()=>{const s=fresh();TalentGame.hireOrdinary(s,'研发部');s.cash=0;TalentGame.settleMonth(s);const loaded=JSON.parse(JSON.stringify(s));loaded.cash=100000;const wage=TalentGame.payroll(loaded);assert(TalentGame.payArrears(loaded).ok);assert(!TalentGame.payArrears(loaded).ok);TalentGame.settleMonth(loaded);assert.equal(100000-loaded.cash,2*wage)});
check('旧存档不伪造历史欠薪与流水',()=>{const s=fresh();delete s.cashbook;s.report.months=[{year:1983,month:12,net:9}];GameCash.ensure(s);assert.equal(s.cashbook.pending.length,0);assert.equal(TalentGame.arrears(s),0);assert.equal(s.report.months[0].net,9);s.cash-=123;const row=ReportGame.recordMonth(s,{year:1984,month:1},{payroll:123});assert.equal(row.outflow['未分类变动'],123);assert.equal(row.outflow['工资'],undefined)});
check('消息存档保留经营结果',()=>{const s=fresh();SystemGame.recordNotices(s,['项目逾期','培训完成']);const loaded=JSON.parse(JSON.stringify(s));// R11(2026-09-27): 月度 notice 聚合为单条消息(治 96 月挂机 200+ 未读), text 含全部条目
const agg=SystemGame.messages(loaded).find(m=>m.type==='月结记录');assert(agg&&agg.text.includes('项目逾期')&&agg.text.includes('培训完成'),'聚合消息应含全部月度动态');SystemGame.markAllRead(loaded);assert.equal(SystemGame.unread(loaded),0)});
check('技术战略不能绕过研发暂停',()=>{const s=fresh();s.report.strategy={id:'technology',name:'技术突破',monthsLeft:12};s.operations.project={status:'developing',progress:40,tech:50};ReportGame.settleAnnualStrategy(s);assert.equal(s.operations.project.progress,40);s.operations.project.lastTeamEffect={date:'1984年1月'};ReportGame.settleAnnualStrategy(s);assert.equal(s.operations.project.progress,43)});
check('研发负责人不可被绕过调配限制直接解雇',()=>{const s=fresh();TalentGame.hireOrdinary(s,'研发部');const e=s.talent.employees[0];s.operations.project={status:'developing',teamLeader:e.id};const cash=s.cash;assert(!TalentGame.dismiss(s,e.id).ok);assert.equal(s.cash,cash);assert.equal(s.talent.employees.length,1)});
check('连续120个月实际收支对账',()=>{const s=fresh();TalentGame.hire(s,'C01');let count=0;for(let i=0;i<120;i++){const period={year:s.year,month:s.month};s.months++;s.settlingMonth=true;for(const g of [EstateGame,OperationsGame,MarketGame,CompanyGame,TalentGame])g.settleMonth(s);const r=ReportGame.recordMonth(s,period);assert(Math.abs(r.opening+r.income-r.expense-r.closing)<.01);assert(!r.transactions.some(t=>t.category==='未分类变动'));assert(Number.isFinite(s.cash));assert(s.market.share+s.market.competitors.reduce((n,c)=>n+c.share,0)<=100.01);count+=r.transactions.length;delete s.settlingMonth;if(++s.month>12){s.month=1;s.year++}ReportGame.settleLicenses(s);ProgressionGame.settleEconomy(s)}console.log('120个月流水',count,'条，期末现金',s.cash,'欠薪',TalentGame.arrears(s))});
// B1（2026-09-29）：经营台策略与宏观策略共享"每月 1 项"全局名额——
// 修复前两页各有独立额度字段（operations.lastFocusPeriod / progression.economy.strategyMonth），
// 同月可以两边各调一次价。负向验证：删掉任一侧判定后此断言立红。
check('月度策略名额全局唯一（经营台与宏观共享）',()=>{
  const mk=()=>{const s=fresh();s.year=2000;s.month=6;s.months=200;s.staff=2;s.ability=70;
    s.market.agencies.push({id:'router',status:'active',name:'路由器',price:3000,cost:1500,inventory:50,sold:10,monthsLeft:12});
    return s};
  const a=mk();
  assert(OperationsGame.chooseMonthlyFocus(a,'pricing').ok,'先执行经营台调价应成功');
  const m1=ProgressionGame.applyMacro(a,'pricing');
  assert(!m1.ok&&/共享/.test(m1.message),'同月宏观调价必须被拒，实际：'+m1.message);
  const b=mk();
  assert(ProgressionGame.applyMacro(b,'lock').ok,'先执行宏观供应锁应成功');
  const f1=OperationsGame.chooseMonthlyFocus(b,'morale');
  assert(!f1.ok&&/共享/.test(f1.message),'同月经营台策略必须被拒，实际：'+f1.message);
  const c=mk();c.month=7;c.months=201;c.talent.employees.push({id:'E1',name:'员工',dept:'研发部',role:'工程师',ability:60,morale:50,salary:3000,level:1,history:[]});
  assert(OperationsGame.chooseMonthlyFocus(c,'morale').ok,'次月名额恢复');
});

assert.equal(failures.length,0,failures.join(' / '));
