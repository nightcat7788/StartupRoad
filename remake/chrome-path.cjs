const {existsSync}=require('node:fs');
const path=require('node:path');

// Shared browser lookup for tests and diagnostic tools. CHROME_BIN remains an
// explicit override and may be either an absolute path or a command on PATH.
function chromePath(){
  if(process.env.CHROME_BIN)return process.env.CHROME_BIN;
  const candidates=[];
  if(process.platform==='win32'){
    const drive=process.env.SystemDrive||path.parse(process.env.LOCALAPPDATA||'C:\\').root;
    const roots=[process.env.PROGRAMFILES,process.env['PROGRAMFILES(X86)'],process.env.LOCALAPPDATA,
      path.join(drive,'Program Files'),path.join(drive,'Program Files (x86)')];
    for(const root of roots){
      if(root)candidates.push(path.join(root,'Google','Chrome','Application','chrome.exe'));
    }
  }else if(process.platform==='darwin'){
    candidates.push(
      '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
      path.join(process.env.HOME||'', 'Applications','Google Chrome.app','Contents','MacOS','Google Chrome')
    );
  }else{
    candidates.push('/usr/bin/google-chrome','/usr/bin/google-chrome-stable','/usr/bin/chromium','/usr/bin/chromium-browser');
  }
  const found=candidates.find(candidate=>candidate&&existsSync(candidate));
  if(found)return found;
  throw new Error('Chrome not found. Install Chrome or set CHROME_BIN to the browser executable.');
}

module.exports=chromePath;
