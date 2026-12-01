// 存档同步 LZW + UTF-16 安全编解码模块（从 app.js 独立抽离，纯函数零外部依赖）。
(function(){
  'use strict';
  var ENCODING='lzw-utf16-v1';
  function encodeBytes(bytes){
    if(!bytes.length)return '';
    var dict=new Map(),nextCode=257,width=20,buffer=0,bits=0,out=[];
    for(var i=0;i<256;i++)dict.set(String.fromCharCode(i),i);
    function write(code){
      buffer+=code*Math.pow(2,bits);bits+=width;
      while(bits>=15){out.push(String.fromCharCode((buffer%32768)+32));buffer=Math.floor(buffer/32768);bits-=15}
    }
    var w='';
    for(var offset=0;offset<bytes.length;offset++){
      var c=String.fromCharCode(bytes[offset]);if(!w){w=c;continue}
      var wc=w+c;
      if(dict.has(wc)){w=wc;continue}
      write(dict.get(w));if(nextCode<1048576)dict.set(wc,nextCode++);
      w=c;
    }
    if(w)write(dict.get(w));write(256);
    if(bits)out.push(String.fromCharCode((buffer%32768)+32));
    return out.join('');
  }
  function decodeBytes(text){
    if(!text)return new Uint8Array(0);
    var dict=Array.from({length:256},function(_,i){return String.fromCharCode(i)}),nextCode=257,width=20,position=0,buffer=0,bits=0;
    function read(){
      while(bits<width){if(position>=text.length)return null;buffer+=(text.charCodeAt(position++)-32)*Math.pow(2,bits);bits+=15}
      var code=buffer%Math.pow(2,width);buffer=Math.floor(buffer/Math.pow(2,width));bits-=width;return code;
    }
    var first=read();if(first===256)return new Uint8Array(0);
    if(first===null||first<0||first>255)throw Error('压缩存档头无效');
    var previous=dict[first],chunks=[previous];
    while(true){
      var code=read();if(code===null)throw Error('压缩存档不完整');if(code===256)break;
      var entry=code<nextCode?dict[code]:code===nextCode?previous+previous.charAt(0):null;
      if(!entry)throw Error('压缩存档字典无效：code='+code+' next='+nextCode+' width='+width+' position='+position);
      chunks.push(entry);if(nextCode<1048576)dict[nextCode++]=previous+entry.charAt(0);
      previous=entry;
    }
    var decoded=chunks.join(''),bytes=new Uint8Array(decoded.length);
    for(var i=0;i<decoded.length;i++)bytes[i]=decoded.charCodeAt(i);
    return bytes;
  }
  // 内容校验（2026-11-30 修复审查 P2）：LZW 解码对单字符损坏有一定的「自愈」倾向——审查实测 4000 次单字符变异中
  // 15 次解出一个语法合法但内容不同的对象，读档后表现为存档被悄悄改写。
  // 信封里附带内容的 FNV-1a 校验值；deserialize 时校验，不匹配返回 null（走「存档损坏」路径而不是加载错数据）。
  // 向后兼容：没有 zgcHash 字段的旧存档照常读取（只在字段存在时校验）。
  // 与 rng.js 的 hashText 同算法，此处内联以保持本模块零依赖。
  function contentHash(text){var h=2166136261;for(var i=0;i<text.length;i++){h^=text.charCodeAt(i);h=Math.imul(h,16777619)}return (h>>>0).toString(16)}
  function serialize(data){
    var json=JSON.stringify(data),bytes=new TextEncoder().encode(json);
    return {version:2,company:data.company,saveMeta:data.saveMeta,year:data.year,month:data.month,zgcEncoding:ENCODING,zgcHash:contentHash(json),data:encodeBytes(bytes)};
  }
  function deserialize(data){
    if(!data||data.zgcEncoding!==ENCODING||typeof data.data!=='string')return data;
    try{
      var json=new TextDecoder().decode(decodeBytes(data.data));
      if(typeof data.zgcHash==='string'&&contentHash(json)!==data.zgcHash)return null;
      return JSON.parse(json);
    }catch(_){return null}
  }
  window.SaveCodec={ENCODING:ENCODING,encodeBytes:encodeBytes,decodeBytes:decodeBytes,serialize:serialize,deserialize:deserialize};
})();
