const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');

const root=__dirname,html=fs.readFileSync(path.join(root,'index.html'),'utf8');
const nav=[...html.matchAll(/data-page="([^"]+)"/g)].map(x=>x[1]);
assert.deepEqual(nav,['home','operations','market','company','talent','report']);

const parentPath='..'+'/',forbidden=['<if'+'rame','旧'+'界面','旧版'+' DOM','旧版'+' CSS','estate-brick-realistic'+'-v2.webp','estate-glass-realistic'+'-v2.webp'];
for(const name of fs.readdirSync(root).filter(x=>/\.(html|css|js)$/.test(x))){
  const source=fs.readFileSync(path.join(root,name),'utf8');
  for(const token of forbidden)assert(!source.includes(token),`${name} 引用了禁止内容：${token}`);
  assert(!source.includes(parentPath),`${name} 引用了重制目录外的文件`);
}
for(const name of [
  'game-art/building-atlas-transparent-v2.webp',
  'game-art/estate-district-map-v2.webp','game-art/district-map-master.webp',
  'game-art/electronics-street-operations.webp','game-art/market-china-map.webp',
  'game-art/title-screen-key-art.webp','ui-reference-pack/scenes/company-assets-campus.webp',
  'ui-reference-pack/scenes/operations-campus-overview.webp','ui-reference-pack/scenes/property-trading-campus.webp'
])assert(fs.existsSync(path.join(root,'assets',name)),`缺少重制版独立视觉素材：${name}`);
console.log('REMAKE ISOLATION PASS · standalone assets / exact six-nav / no legacy UI references');
