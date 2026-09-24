// 常驻静态服务器（试玩用）：node tools/playtest-server.mjs
import http from 'http';import fs from 'fs';import path from 'path';import {fileURLToPath} from 'url';
const root=path.join(path.dirname(fileURLToPath(import.meta.url)),'..','remake');
const MIME={'.html':'text/html','.js':'text/javascript','.css':'text/css','.webp':'image/webp','.png':'image/png','.svg':'image/svg+xml','.json':'application/json'};
http.createServer((req,res)=>{
  const p=path.join(root,req.url==='/'?'index.html':decodeURIComponent(req.url.split('?')[0]));
  try{const d=fs.readFileSync(p);res.writeHead(200,{'Content-Type':MIME[path.extname(p)]||'application/octet-stream'});res.end(d)}
  catch{res.writeHead(404);res.end('nf')}
}).listen(8941,'127.0.0.1',()=>console.log('PLAYTEST SERVER http://127.0.0.1:8941'));
