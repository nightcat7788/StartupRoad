(function(){
  'use strict';
  // ── 音效引擎（2026-09-25 新增）─────────────────────────────────────────────
  // 设计取舍：全项目此前零音频。外挂 mp3/ogg 会重新把 assets 从 16MB 顶上去，
  // 且与"单文件 bundle + 零外部依赖"的工程铁律冲突。这里改用 Web Audio 程序化合成：
  // 0 字节素材、0 个网络请求、可随开关即时静音。
  //
  // 三条硬约束：
  // 1) 不得影响游戏状态——音量/开关存 localStorage 独立 key，绝不进 state（存档结构与
  //    release-health-probe 的体积断言都不该被音频偏好污染）。
  // 2) 不得使用 Math.random——音高抖动用播放计数的确定性偏移派生（随机铁律）。
  // 3) 无音频设备 / 未解锁 / headless 全部静默返回 false，绝不抛错打断经营流程。
  var KEY='zgc_remake_audio_v1';
  var DEFAULT={on:true,volume:45,bgmOn:false,bgmVolume:30};
  var ctx=null,master=null,bgmGain=null,unlocked=false,pref=read(),lastAt={},playCount=0,eraAct=1,bgmTimer=null,bgmStep=0;
  // 五幕氛围音阶（1984–2026）：确定性循环和声，零随机数、零外挂音频文件。
  var ERA_SCALES={
    1:[261.63,293.66,329.63,392.00,440.00,329.63,293.66,261.63],
    2:[293.66,329.63,392.00,440.00,493.88,440.00,392.00,329.63],
    3:[293.66,369.99,440.00,493.88,587.33,493.88,440.00,369.99],
    4:[220.00,261.63,329.63,392.00,440.00,392.00,329.63,261.63],
    5:[261.63,329.63,349.23,440.00,523.25,440.00,349.23,329.63]
  };
  // 合成目标是可切换的：正常播放指向实时 ctx，离线校验指向 OfflineAudioContext。
  // 没有这层间接，就没有任何自动化手段能证明"音效真的有声音"（无声卡环境只能人工听）。
  var A=null,G=null;

  function read(){
    try{
      var raw=window.localStorage&&window.localStorage.getItem(KEY);
      if(!raw)return Object.assign({},DEFAULT);
      var v=JSON.parse(raw);
      return {on:v.on!==false,volume:clampVolume(v.volume,DEFAULT.volume),bgmOn:v.bgmOn===true,bgmVolume:clampVolume(v.bgmVolume,DEFAULT.bgmVolume)};
    }catch(_){return Object.assign({},DEFAULT)}
  }
  function write(){try{window.localStorage&&window.localStorage.setItem(KEY,JSON.stringify(pref))}catch(_){/* 隐私模式下静默降级为单次会话生效 */}}
  function clampVolume(v,fallback){if(fallback===undefined)fallback=DEFAULT.volume;v=Number(v);if(!isFinite(v))return fallback;return Math.max(0,Math.min(100,Math.round(v)))}
  function supported(){return typeof window!=='undefined'&&!!(window.AudioContext||window.webkitAudioContext)}

  // 浏览器自动播放策略：AudioContext 必须在用户手势里创建/恢复。
  // 在任意首次 pointerdown / keydown 上解锁一次，之后整局都可直接发声。
  function unlock(){
    if(unlocked)return true;
    if(!supported())return false;
    try{
      var Ctor=window.AudioContext||window.webkitAudioContext;
      ctx=new Ctor();
      master=ctx.createGain();
      master.gain.value=pref.on?pref.volume/100*0.5:0;
      master.connect(ctx.destination);
      bgmGain=ctx.createGain();
      bgmGain.gain.value=pref.bgmOn?pref.bgmVolume/100*0.14:0;
      bgmGain.connect(ctx.destination);
      unlocked=true;
    }catch(_){ctx=null;master=null;bgmGain=null;return false}
    if(ctx.state==='suspended'&&ctx.resume)try{ctx.resume()}catch(_){}
    syncBgmLoop();
    return true;
  }
  function resume(){if(ctx&&ctx.state==='suspended'&&ctx.resume)try{ctx.resume()}catch(_){}}
  function ready(){return !!(pref.on&&unlocked&&ctx&&master)}

  // 单个音：type 波形 + 指数衰减包络，避免爆音（click/pop）。
  function tone(opts){
    var c=A||ctx,t0=c.currentTime+(opts.delay||0),dur=opts.dur||0.12;
    var osc=c.createOscillator(),g=c.createGain();
    osc.type=opts.type||'sine';
    osc.frequency.setValueAtTime(opts.freq,t0);
    if(opts.to)osc.frequency.exponentialRampToValueAtTime(Math.max(20,opts.to),t0+dur);
    var peak=(opts.gain==null?0.5:opts.gain);
    g.gain.setValueAtTime(0.0001,t0);
    g.gain.exponentialRampToValueAtTime(peak,t0+Math.min(0.02,dur*0.25));
    g.gain.exponentialRampToValueAtTime(0.0001,t0+dur);
    osc.connect(g);g.connect(G||master);
    osc.start(t0);osc.stop(t0+dur+0.02);
  }
  // 音序：一组音符按 step 依次起音。
  function seq(notes,spec){
    for(var i=0;i<notes.length;i++){
      tone({freq:notes[i],dur:spec.dur,type:spec.type,gain:spec.gain,delay:(spec.delay||0)+i*(spec.step||0.075),to:spec.glide?notes[i]*spec.glide:0});
    }
  }
  // 噪声层（低频"落地感"，用于竣工 / 付款这类需要体量的反馈）。
  function thunk(delay){
    var c=A||ctx,t0=c.currentTime+(delay||0),len=Math.floor(c.sampleRate*0.18);
    var buf=c.createBuffer(1,len,c.sampleRate),data=buf.getChannelData(0);
    for(var i=0;i<len;i++)data[i]=(Math.sin(i*0.09)+Math.sin(i*0.031))*Math.exp(-i/(len*0.28))*0.28;
    var src=c.createBufferSource();src.buffer=buf;
    var g=c.createGain();g.gain.setValueAtTime(0.35,t0);g.gain.exponentialRampToValueAtTime(0.0001,t0+0.18);
    src.connect(g);g.connect(G||master);src.start(t0);src.stop(t0+0.2);
  }

  // 音效表。频率按十二平均律排，听感是"上行=好事、下行=坏事"，玩家不看字也能分辨。
  var VOICES={
    click:   function(){tone({freq:660,dur:0.05,type:'triangle',gain:0.30})},
    tap:     function(){tone({freq:520,dur:0.06,type:'triangle',gain:0.22})},
    cashIn:  function(){seq([784,1046],{dur:0.10,step:0.08,type:'sine',gain:0.42})},
    cashOut: function(){seq([523,392],{dur:0.12,step:0.09,type:'sine',gain:0.38})},
    monthUp: function(){seq([523,659,784],{dur:0.10,step:0.085,type:'triangle',gain:0.34})},
    monthFlat:function(){seq([523,659],{dur:0.09,step:0.08,type:'triangle',gain:0.28})},
    monthDown:function(){seq([659,523,392],{dur:0.11,step:0.09,type:'triangle',gain:0.32})},
    success: function(){seq([523,659,784,1046],{dur:0.11,step:0.07,type:'sine',gain:0.42})},
    release: function(){seq([440,554,659,880],{dur:0.16,step:0.10,type:'sine',gain:0.36})},
    achieve: function(){seq([659,880,1318],{dur:0.13,step:0.075,type:'sine',gain:0.40})},
    fail:    function(){seq([392,311],{dur:0.20,step:0.13,type:'sawtooth',gain:0.26});thunk(0.02)},
    alert:   function(){tone({freq:880,dur:0.06,type:'square',gain:0.22});tone({freq:880,dur:0.06,type:'square',gain:0.22,delay:0.13})},
    build:   function(){thunk(0);seq([196,262,330],{dur:0.14,step:0.09,type:'triangle',gain:0.30,delay:0.05})},
    hire:    function(){seq([587,784],{dur:0.10,step:0.08,type:'sine',gain:0.34})},
    actChange:function(){seq([392,494,587,784],{dur:0.20,step:0.11,type:'triangle',gain:0.34})},
    hallOfFame:function(){seq([523,659,784,1046,1318],{dur:0.16,step:0.08,type:'sine',gain:0.36})}
  };

  // 每种音效的最小间隔，防止长按/连点把同一音叠成噪音。
  // 节流间隔(ms)。注意：月结音效实际名为 monthUp/monthFlat/monthDown（见 87-89），
  // 旧配置写 month:600 永不命中（THROTTLE['monthUp'] 为 undefined → 回落默认 120），已修正为逐名配置。
  var THROTTLE={click:40,tap:40,alert:400,monthUp:600,monthFlat:600,monthDown:600};
  function play(name){
    if(!pref.on)return false;
    var voice=VOICES[name];
    if(!voice)return false;
    if(!ready())return false;
    var now=(ctx.currentTime||0)*1000,gap=THROTTLE[name]||120;
    if(lastAt[name]&&now-lastAt[name]<gap)return false;
    lastAt[name]=now;
    playCount++;
    try{resume();voice()}catch(_){return false}
    return true;
  }
  // 离线渲染一个音效，返回 Promise<AudioBuffer>。仅供测试证明"这段合成真的有波形"，
  // 不参与正常播放路径。
  function render(name){
    if(!VOICES[name])return Promise.resolve(null);
    if(typeof window==='undefined'||!window.OfflineAudioContext)return Promise.resolve(null);
    try{
      var oc=new window.OfflineAudioContext(1,44100,44100),g=oc.createGain();
      g.gain.value=0.5;g.connect(oc.destination);
      var saveA=A,saveG=G;A=oc;G=g;
      try{VOICES[name]()}finally{A=saveA;G=saveG}
      return oc.startRendering();
    }catch(_){return Promise.resolve(null)}
  }
  function bgmTick(){
    if(!pref.bgmOn||!unlocked||!ctx||!bgmGain||ctx.state==='suspended')return;
    var scale=ERA_SCALES[eraAct]||ERA_SCALES[1];
    var freq=scale[bgmStep%scale.length];
    bgmStep++;
    try{
      var t0=ctx.currentTime,osc=ctx.createOscillator(),g=ctx.createGain();
      osc.type=(eraAct>=3?'sine':'triangle');
      osc.frequency.setValueAtTime(freq,t0);
      g.gain.setValueAtTime(0.0001,t0);
      g.gain.exponentialRampToValueAtTime(0.32,t0+0.18);
      g.gain.exponentialRampToValueAtTime(0.0001,t0+1.15);
      osc.connect(g);g.connect(bgmGain);
      osc.start(t0);osc.stop(t0+1.2);
    }catch(_){}
  }
  function stopBgmLoop(){if(bgmTimer&&typeof clearInterval==='function'){clearInterval(bgmTimer);bgmTimer=null}}
  function syncBgmLoop(){
    if(pref.bgmOn&&unlocked&&ctx&&bgmGain&&typeof setInterval==='function'){
      if(!bgmTimer){bgmTick();bgmTimer=setInterval(bgmTick,1250)}
    }else{stopBgmLoop()}
  }
  function setEnabled(value){pref.on=!!value;write();applyGain();if(pref.on)unlock();return pref.on}
  function setVolume(value){pref.volume=clampVolume(value,DEFAULT.volume);write();applyGain();return pref.volume}
  function setBgmEnabled(value){pref.bgmOn=!!value;write();applyGain();if(pref.bgmOn)unlock();syncBgmLoop();return pref.bgmOn}
  function setBgmVolume(value){pref.bgmVolume=clampVolume(value,DEFAULT.bgmVolume);write();applyGain();return pref.bgmVolume}
  function setEraAct(act){var n=Number(act);if(isFinite(n)&&n>=1&&n<=5)eraAct=Math.round(n);return eraAct}
  function applyGain(){
    if(master)try{master.gain.value=pref.on?pref.volume/100*0.5:0}catch(_){}
    if(bgmGain)try{bgmGain.gain.value=pref.bgmOn?pref.bgmVolume/100*0.14:0}catch(_){}
  }
  function status(){return {on:pref.on,volume:pref.volume,bgmOn:pref.bgmOn,bgmVolume:pref.bgmVolume,eraAct:eraAct,unlocked:unlocked,supported:supported(),played:playCount}}
  // 音效是纯表现层：存档导入导出不携带，换设备回到默认值。
  function reset(){pref=Object.assign({},DEFAULT);eraAct=1;stopBgmLoop();write();applyGain();return status()}

  if(typeof window!=='undefined'){
    var kick=function(){unlock();window.removeEventListener('pointerdown',kick);window.removeEventListener('keydown',kick)};
    window.addEventListener('pointerdown',kick,{once:false});
    window.addEventListener('keydown',kick,{once:false});
  }

  var api={play:play,unlock:unlock,setEnabled:setEnabled,setVolume:setVolume,setBgmEnabled:setBgmEnabled,setBgmVolume:setBgmVolume,setEraAct:setEraAct,status:status,reset:reset,render:render,voices:function(){return Object.keys(VOICES)}};
  if(typeof window!=='undefined')window.SfxGame=api;
  if(typeof module!=='undefined'&&module.exports)module.exports=api;
})();
