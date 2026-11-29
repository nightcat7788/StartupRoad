// 常驻静态服务器（试玩用）：npm run dev -- --host 127.0.0.1 --port 8941
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

const root=path.join(path.dirname(fileURLToPath(import.meta.url)),'..','remake');
const args=process.argv.slice(2);
function option(name,fallback){
  const inline=args.find(arg=>arg.startsWith('--'+name+'='));
  if(inline)return inline.slice(name.length+3);
  const index=args.indexOf('--'+name);
  return index>=0&&args[index+1]&&!args[index+1].startsWith('--')?args[index+1]:fallback;
}
const host=option('host','127.0.0.1'),port=Number(option('port',process.env.PORT||8941));
if(!Number.isInteger(port)||port<1||port>65535)throw new Error('Invalid preview port: '+port);
const MIME={'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.webp':'image/webp','.png':'image/png','.svg':'image/svg+xml','.json':'application/json; charset=utf-8'};
http.createServer((req,res)=>{
  let pathname;
  try{pathname=decodeURIComponent(new URL(req.url||'/','http://localhost').pathname)}catch{res.writeHead(400);res.end('Bad request');return}
  const file=path.resolve(root,'.'+(pathname==='/'?'/index.html':pathname));
  if(file!==root&&!file.startsWith(root+path.sep)){res.writeHead(403);res.end('Forbidden');return}
  try{
    const data=fs.readFileSync(file);
    res.writeHead(200,{'Content-Type':MIME[path.extname(file)]||'application/octet-stream','Cache-Control':'no-cache'});
    res.end(data);
  }catch{res.writeHead(404);res.end('Not found')}
}).listen(port,host,()=>console.log('PLAYTEST SERVER http://'+host+':'+port));
