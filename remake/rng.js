(function(){
  'use strict';
  // 存档内带种子的随机数发生器（xorshift32 + FNV-1a 派生）。
  //
  // 为什么替换原来的 (月份×常数)%100：
  //   那种公式给定月份即可反推结果，"风险"变成可绕开的日程表——玩家挑月出手、拆金额避逾期。
  // 设计约束：
  //   ① 玩家不可按月份推算（值取决于存档种子，种子不暴露给玩家）；
  //   ② 同一存档完全可复现（种子存进 state）；
  //   ③ 全新开局可复现（种子由公司名/CEO/开局时间指纹生成，测试与实机一致）；
  //   ④ 预览类计算必须幂等——预览看到的结果就是执行的结果（用 seeded，不用 roll）。
  function hashText(text){var h=2166136261;for(var i=0;i<text.length;i++){h^=text.charCodeAt(i);h=Math.imul(h,16777619)}return h>>>0}
  // 雪崩混淆：FNV 直接取模时，key 末位数字变化会让输出等差变化（仍可查表推算），
  // 必须先打散位相关性再取模。
  function mix(x){x=x>>>0;x^=x>>>16;x=Math.imul(x,2246822507)>>>0;x^=x>>>13;x=Math.imul(x,3266489909)>>>0;x^=x>>>16;return x>>>0}
  function fingerprint(state){return [(state&&state.company)||'',(state&&state.ceoName)||'',(state&&state.months)||0,(state&&state.year)||1984].join('|')}
  function create(state){return {seed:hashText(fingerprint(state))||1,calls:0}}
  function ensure(state){
    if(!state||typeof state!=='object')return {seed:1,calls:0};
    if(!state.rng||typeof state.rng!=='object'||!Number.isFinite(state.rng.seed))state.rng=create(state);
    if(!Number.isFinite(state.rng.calls))state.rng.calls=0;
    return state.rng;
  }
  // 推进型随机：每次调用都改变种子，用于"一次性事件"（记录里会存下结果）。
  function next(state){var rng=ensure(state),x=rng.seed;x^=x<<13;x>>>=0;x^=x>>>17;x^=x<<5;x>>>=0;rng.seed=x||1;rng.calls++;return rng.seed}
  function roll(state){return next(state)%100}
  function chance(state,percent){return roll(state)<percent}
  // 稳定型随机：同一个存档、同一个 key 永远同值，用于预览/重复渲染等幂等场景。
  // key 必须带上实体 id 与月份，保证不同对象、不同月份取值不同。
  function seeded(state,key,spread){var rng=ensure(state),h=mix(hashText(String(rng.seed)+'|'+String(key)));return h%(spread||100)}
  // #8.3 可观测性：seeded 的旁路记录（不改变随机结果）。decisions 环形 500 条，
  // 供长局 trace 定位"这一月为什么发生事故"——输入 months+key 可精确重放。
  // 注意：只在生产代码的 7 个关键决策点调用，渲染层循环里禁止调用（会灌爆环形缓冲）。
  var DECISION_LOG_LIMIT=500;
  function recordDecision(state,key,spread){
    var rng=ensure(state),h=mix(hashText(String(rng.seed)+'|'+String(key))),result=h%(spread||100);
    if(!Array.isArray(state.rng.decisions))state.rng.decisions=[];
    state.rng.decisions.unshift({month:Number(state&&state.months)||0,key:String(key),seed:rng.seed,roll:result,spread:spread||100});
    if(state.rng.decisions.length>DECISION_LOG_LIMIT)state.rng.decisions=state.rng.decisions.slice(0,DECISION_LOG_LIMIT);
    return result;
  }
  function replayDecision(state,months,key){
    var rng=ensure(state),rows=state.rng.decisions||[],hit=rows.find(function(x){return x.month===months&&x.key===String(key)});
    return hit||null;
  }
  function reset(state){state.rng=create(state);return state.rng}
  var api={ensure:ensure,create:create,next:next,roll:roll,chance:chance,seeded:seeded,reset:reset,hashText:hashText,recordDecision:recordDecision,replayDecision:replayDecision,decisionLogLimit:DECISION_LOG_LIMIT};
  window.GameRandom=api;
  if(typeof module==='object'&&module.exports)module.exports=api;
})();
