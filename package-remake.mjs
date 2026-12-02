import {access, mkdir, mkdtemp, readFile, readdir, rm, writeFile, copyFile} from 'node:fs/promises';
import {constants} from 'node:fs';
import {dirname, join, resolve} from 'node:path';
import {fileURLToPath, pathToFileURL} from 'node:url';
import {tmpdir} from 'node:os';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';

const root=dirname(fileURLToPath(import.meta.url));
export const defaultVersion='1.0.0';
function validateVersion(version){if(!/^[0-9][0-9A-Za-z._-]*$/.test(version))throw Error('Invalid release version');}

export async function stageRemake(destination,version=defaultVersion){
  validateVersion(version);
  const source=join(root,'remake'),html=await readFile(join(source,'index.html'),'utf8');
  const files=['index.html',...new Set([...html.matchAll(/(?:src|href)="([^"#]+)"/g)].map(m=>m[1]))];
  // data: 与 http(s): 外链不进包（favicon 占位 / 远程资源）；?v= 缓存参数剥离后再校验文件名。
  const external=f=>/^(data|https?):/i.test(f);
  for(const file of files)if(!external(file)&&!/^[a-zA-Z0-9._-]+\.(html|css|js)(\?.*)?$/.test(file))throw Error('Unexpected entry dependency: '+file);
  const local=files.filter(f=>!external(f));
  await mkdir(destination); // Refuse to silently overwrite an existing release.
  const disk=f=>f.split('?')[0];
  for(const file of local)await copyFile(join(source,disk(file)),join(destination,disk(file)));
  // Ship only the artwork the build actually references; the source assets folder
  // also holds unused drafts and superseded renders that players never download.
  const assets=new Set();
  for(const file of local){
    const name=disk(file);
    if(!/\.(css|js|html)$/.test(name))continue;
    const text=await readFile(join(source,name),'utf8');
    for(const match of text.matchAll(/assets\/[A-Za-z0-9._-]+(?:\/[A-Za-z0-9._-]+)*/g))assets.add(match[0]);
  }
  for(const relative of assets){
    if(relative.includes('..'))throw Error('Refusing to copy an asset outside assets/: '+relative);
    const origin=join(source,relative);
    await access(origin,constants.R_OK).catch(()=>{throw Error('Missing referenced asset: '+relative)});
    await mkdir(join(destination,dirname(relative)),{recursive:true});
    await copyFile(origin,join(destination,relative));
  }
  await copyFile(join(source,'RELEASE.md'),join(destination,'README.md'));
  const hashes={};
  async function scan(folder,prefix=''){
    for(const entry of (await readdir(folder,{withFileTypes:true})).sort((a,b)=>a.name.localeCompare(b.name))){
      const name=prefix+entry.name;
      if(entry.isDirectory())await scan(join(folder,entry.name),name+'/');
      else hashes[name]=createHash('sha256').update(await readFile(join(folder,entry.name))).digest('hex');
    }
  }
  await scan(destination);
  let commit=null;
  try{commit=execFileSync('git',['rev-parse','--short','HEAD'],{cwd:root,encoding:'utf8'}).trim()||null}catch(_){}
  await writeFile(join(destination,'release-info.json'),JSON.stringify({version,commit,source:'remake',entry:'index.html',files:hashes},null,2)+'\n');
  return destination;
}

export async function packageRemake(version=defaultVersion,output=resolve(root,'../release')){
  validateVersion(version);
  const stage=await mkdtemp(join(tmpdir(),'zgc-remake-package-')),name='zhongguancun-remake-v'+version;
  try{
    await stageRemake(join(stage,name),version);
    if(process.platform==='win32'){
      // Windows 默认没有 Info-ZIP；系统 bsdtar 可生成使用正斜杠的可移植 ZIP。
      execFileSync(join(process.env.SystemRoot||'C:\\Windows','System32','tar.exe'),['-a','-cf',join(stage,'package.zip'),name],{cwd:stage});
    }else execFileSync('zip',['-qr',join(stage,'package.zip'),name],{cwd:stage});
    await mkdir(output,{recursive:true});
    const archive=join(output,name+'.zip');
    await copyFile(join(stage,'package.zip'),archive,constants.COPYFILE_EXCL);
    return archive;
  }finally{await rm(stage,{recursive:true,force:true});}
}

if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
  packageRemake(process.argv[2]||defaultVersion).then(console.log).catch(error=>{console.error(error.message);process.exitCode=1});
}
