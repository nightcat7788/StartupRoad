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
  function serialize(data){
    var bytes=new TextEncoder().encode(JSON.stringify(data));
    return {version:2,company:data.company,saveMeta:data.saveMeta,year:data.year,month:data.month,zgcEncoding:ENCODING,data:encodeBytes(bytes)};
  }
  function deserialize(data){
    if(!data||data.zgcEncoding!==ENCODING||typeof data.data!=='string')return data;
    try{return JSON.parse(new TextDecoder().decode(decodeBytes(data.data)))}catch(_){return null}
  }
  window.SaveCodec={ENCODING:ENCODING,encodeBytes:encodeBytes,decodeBytes:decodeBytes,serialize:serialize,deserialize:deserialize};
})();
