const assert = require('node:assert/strict');
const fs = require('node:fs');
const {JSDOM} = require('jsdom');
const appleScript = fs.readFileSync('web/downloads/apple_channels.js','utf8');
const html = fs.readFileSync('web/downloads/index.html','utf8').replace('<script src="/downloads/apple_channels.js"></script>','<script>'+appleScript+'</script>');
const base = {available:true,version:'2.4.0',build_number:18,sha256:'a'.repeat(64),size_bytes:1234,distribution:'developer_id_notarized',architectures:['arm64','x86_64']};
async function page(available){
 const dom = new JSDOM(html,{url:'https://certifications.asodya.com/downloads/',runScripts:'dangerously',beforeParse(window){
  window.matchMedia=()=>({matches:false});
  window.fetch=async url=>{if(available==='error')throw new Error('unavailable');const platform=url.split('/').pop();return {ok:true,json:async()=> !available ? {available:false} : platform==='ios' ? {available:true,platform,version:'2.4.0',build_number:18,distribution:'testflight',install_url:'https://testflight.apple.com/join/AbCd1234'} : {...base,platform,download_path:'/apps/certifications/v1/downloads/'+platform+'/zip'}};};
 }});
 await new Promise(resolve=>setTimeout(resolve,20));return dom;
}
(async()=>{
 const ready=await page(true);const doc=ready.window.document;
 assert.equal(doc.querySelectorAll('[data-apple-channel="macos"] .apple-actions a').length,1,'universal Mac has one installer');
 assert.equal(doc.querySelector('[data-apple-channel="macos"] .apple-actions a').href,'https://api.asodya.com/apps/certifications/v1/downloads/macos-arm64/zip');
 assert.equal(doc.querySelector('[data-apple-channel="ios"] .apple-actions a').href,'https://testflight.apple.com/join/AbCd1234');
 const language=doc.querySelector('#language');language.value='pt';language.dispatchEvent(new ready.window.Event('change'));
 assert.equal(doc.querySelector('[data-apple-channel="ios"] .apple-actions a').textContent,'Instalar no iPhone / iPad');
 language.value='th';language.dispatchEvent(new ready.window.Event('change'));
 assert.equal(doc.documentElement.lang,'th');
 const absent=await page(false);const cards=absent.window.document.querySelectorAll('[data-apple-channel]');
 for(const card of cards){assert.equal(card.querySelectorAll('.apple-actions a').length,0);assert.equal(card.querySelector('a').href,'https://certifications.asodya.com/');assert.equal(card.querySelectorAll('[aria-disabled]').length,0);}
 const failed=await page('error');for(const card of failed.window.document.querySelectorAll('[data-apple-channel]')){assert.equal(card.querySelectorAll('.apple-actions a').length,0);assert.match(card.querySelector('[role=status]').textContent,/Unable to check/);}
 ready.window.close();absent.window.close();failed.window.close();console.log('Actual download-page scripts: ready/unavailable and EN/PT/TH passed');
})().catch(error=>{console.error(error);process.exitCode=1;});
