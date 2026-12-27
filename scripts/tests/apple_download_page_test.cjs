const assert = require('node:assert/strict');
const fs = require('node:fs');
const {JSDOM} = require('jsdom');
const html = fs.readFileSync('web/downloads/index.html', 'utf8');
const api = 'https://api.asodya.com/apps/certifications/v1/downloads/';
const targets = {macos:api+'macos/installer.dmg', iphone:api+'ios/manual.ipa', ipad:api+'ios/manual.ipa'};
function checkCards(doc, labels) {
  for (const [index, device] of ['macos','iphone','ipad'].entries()) {
    const card = doc.querySelector('[data-device='+device+']');
    assert.equal(card.querySelectorAll('a.button').length, 1);
    assert.equal(card.querySelector('a.button').href, targets[device]);
    assert.equal(card.querySelector('a.button').textContent, labels[index]);
    assert.equal(card.querySelectorAll('[aria-disabled],button,[role=status]').length, 0);
    assert.equal(card.querySelectorAll('[data-install-platform]').length, 1);
    assert.ok(!/manual|development|testflight|app store|official|notariz|\bZIP\b/i.test(card.textContent));
  }
}
async function page(fail = false, device = null) {
  const requests = [];
  const dom = new JSDOM(html, {url:'https://certifications.asodya.com/downloads/', runScripts:'dangerously', beforeParse(window) {
    window.matchMedia = () => ({matches:false});
    if (device) {
      Object.defineProperty(window.navigator,'userAgent',{value:device.agent});
      Object.defineProperty(window.navigator,'maxTouchPoints',{value:device.touch || 0});
    }
    window.fetch = async url => {
      requests.push(url);
      if (fail) throw new Error('unavailable');
      const dlPaths = {
        [api+'android']: '/apps/certifications/v1/downloads/android/apk',
        [api+'linux-x64']: '/apps/certifications/v1/downloads/linux-x64/tar.gz',
        [api+'macos/installer']: '/apps/certifications/v1/downloads/macos/installer.dmg',
        [api+'macos']: '/apps/certifications/v1/downloads/macos/development.zip',
        [api+'ios']: '/apps/certifications/v1/downloads/ios/manual.ipa',
      };
      return {ok:true,json:async () => ({version:'2.5.1',size_bytes:1234,sha256:'a'.repeat(64),download_url:dlPaths[url]})};
    };
  }});
  await new Promise(resolve => setTimeout(resolve,20));
  return {dom, requests};
}
(async () => {
  assert.ok(!html.includes('2.4.0'));
  assert.ok(!html.includes('0f60355ffbec37c4cad7cd1cf5e12c459d64b2f9e4129bf2495f7a683851089b'));
  assert.ok(!html.includes('e99aaeec8601f4983ca239deca365b35cb407ba9bf112c8687367170b7932d7f'));
  const fallback = new JSDOM(html,{url:'https://certifications.asodya.com/downloads/'});
  checkCards(fallback.window.document,['Download for macOS','Download for iPhone','Download for iPad']);
  fallback.window.close();
  for (const failure of [false,true]) {
    const {dom,requests} = await page(failure);const doc=dom.window.document;
    assert.equal(doc.querySelectorAll('.grid > .card').length,5);
    assert.equal(requests.length,4);
    assert.deepEqual([...requests].sort(),[api+'android',api+'ios',api+'linux-x64',api+'macos/installer']);
    for (const [locale,labels] of Object.entries({
      en:['Download for macOS','Download for iPhone','Download for iPad'],
      pt:['Baixar para macOS','Baixar para iPhone','Baixar para iPad'],
      th:['ดาวน์โหลดสำหรับ macOS','ดาวน์โหลดสำหรับ iPhone','ดาวน์โหลดสำหรับ iPad']
    })) {
      doc.querySelector('#language').value=locale;
      doc.querySelector('#language').dispatchEvent(new dom.window.Event('change'));
      checkCards(doc,labels);assert.equal(doc.documentElement.lang,locale);
      for (const el of doc.querySelectorAll('[data-i18n]')) assert.ok(el.textContent.trim(),el.dataset.i18n);
      for (const link of doc.querySelectorAll('[data-install-platform]')) {
        link.click();assert.equal(doc.querySelector('#panel-'+link.dataset.installPlatform).hidden,false);
        assert.equal(doc.querySelector('[data-tab='+link.dataset.installPlatform+']').getAttribute('aria-selected'),'true');
      }
    }
    doc.querySelector('[data-platform=linux-x64] [data-install-platform=linux]').click();
    assert.equal(doc.querySelector('#panel-linux').hidden,false);
    assert.equal(doc.querySelectorAll('#linux-command').length,1);
    assert.equal(doc.querySelector('#linux-command').textContent,'curl -fsSL https://certifications.asodya.com/install.sh | bash');
    if (!failure) {
      assert.equal(doc.querySelector('[data-platform=linux-x64] .button').href,api+'linux-x64/tar.gz');
      assert.equal(doc.querySelector('[data-platform=android] .button').href,api+'android/apk');
      for (const device of ['macos','iphone','ipad']) {
        const card = doc.querySelector('[data-device='+device+']');
        assert.ok(card.querySelector('.meta').textContent.includes('2.5.1'));
        assert.equal(card.querySelector('.sha').textContent,'a'.repeat(64));
        assert.equal(card.querySelector('details').hidden,false);
      }
    }
    assert.equal(doc.querySelectorAll('a[href*="github.com"]').length,0);
    dom.window.close();
  }
  for (const [agent,touch,expected] of [['iPhone OS 18_5',5,'ios'],['Macintosh; Intel Mac OS X',5,'ios'],['Macintosh; Intel Mac OS X',0,'macos'],['Linux; Android 15',5,'android'],['X11; Linux x86_64',0,'linux'],['Windows NT 10.0',0,'browser']]) {
    const {dom}=await page(false,{agent,touch});
    assert.equal(dom.window.document.querySelector('[aria-selected=true]').dataset.tab,expected);dom.window.close();
  }
  console.log('One direct Apple CTA/card: fallback+EN/PT/TH, no store/dead placeholders, help, Linux archive/CLI, Android and OS selection passed');
})().catch(error=>{console.error(error);process.exitCode=1;});
