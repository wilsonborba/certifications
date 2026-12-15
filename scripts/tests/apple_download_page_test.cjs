const assert = require('node:assert/strict');
const fs = require('node:fs');
const {JSDOM} = require('jsdom');
const appleScript = fs.readFileSync('web/downloads/apple_channels.js', 'utf8');
const manualScript = fs.readFileSync('web/downloads/manual_channels.js', 'utf8');
const html = fs.readFileSync('web/downloads/index.html', 'utf8').replace(
  '<script src="/downloads/apple_channels.js"></script>', '<script>' + appleScript + '</script>').replace(
    '<script src="/downloads/manual_channels.js"></script>', '<script>' + manualScript + '</script>');
assert.ok(!html.includes('Choose Android for your phone or tablet, or Linux for your desktop'), 'fallback HTML must include all actual platform options');
const base = {available:true, version:'2.4.0', build_number:18, sha256:'a'.repeat(64),
  size_bytes:1234, distribution:'developer_id_notarized', architectures:['arm64','x86_64']};
async function page(available, manual = 'ready', device = null) {
  const requests = [];
  const dom = new JSDOM(html, {url:'https://certifications.asodya.com/downloads/',
    runScripts:'dangerously', beforeParse(window) {
      window.matchMedia = () => ({matches:false});
      if (device) {
        Object.defineProperty(window.navigator,'userAgent',{value:device.agent});
        Object.defineProperty(window.navigator,'maxTouchPoints',{value:device.touch || 0});
      }
      window.fetch = async (url, options = {}) => {
        if (options.method === 'HEAD') {
          assert.equal(options.credentials,'omit');assert.equal(options.redirect,'error');
          requests.push(url);
          const ios = url.endsWith('/ios/manual.ipa');
          const expected = ios ? {size:'15631124', sha:'e99aaeec8601f4983ca239deca365b35cb407ba9bf112c8687367170b7932d7f'}
            : {size:'27980852', sha:'0f60355ffbec37c4cad7cd1cf5e12c459d64b2f9e4129bf2495f7a683851089b'};
          return {status:manual === 'missing' ? 404 : 200, headers:{get(name) {
            return name === 'content-length' ? expected.size : manual === 'wrong' ? 'f'.repeat(64) : expected.sha;
          }}};
        }
        requests.push(url);
        if (available === 'error') throw new Error('unavailable');
        const platform = url.split('/').pop();
        return {ok:true, json:async () => !available ? {available:false} : platform === 'ios'
          ? {available:true, platform, version:'2.4.0', build_number:18,
            distribution:'testflight', install_url:'https://testflight.apple.com/join/AbCd1234'}
          : {...base, platform, download_path:'/apps/certifications/v1/downloads/' + platform + '/zip'}};
      };
    }});
  await new Promise(resolve => setTimeout(resolve, 20));
  return {dom, requests, setManual:value => { manual = value; }};
}
(async () => {
  const {dom:ready, requests} = await page(true);
  const doc = ready.window.document;
  assert.equal(doc.querySelectorAll('.grid > .card').length, 5);
  assert.deepEqual([...doc.querySelectorAll('.grid h2')].map(el => el.textContent),
    ['Android', 'Linux desktop', 'Mac', 'iPhone (iOS)', 'iPad (iPadOS)']);
  assert.equal(doc.querySelectorAll('[data-apple-channel="macos"] .apple-actions a').length, 1,
    'universal Mac has one installer');
  assert.equal(doc.querySelector('[data-apple-channel="macos"] .apple-actions a').href,
    'https://api.asodya.com/apps/certifications/v1/downloads/macos-arm64/zip');
  assert.equal(requests.filter(url => url.endsWith('/downloads/ios')).length, 1,
    'both devices share one verified universal release lookup');
  const language = doc.querySelector('#language');
  const labels = {en:['Install on iPhone', 'Install on iPad'],
    pt:['Instalar no iPhone', 'Instalar no iPad'], th:['ติดตั้งบน iPhone', 'ติดตั้งบน iPad']};
  for (const [locale, expected] of Object.entries(labels)) {
    language.value = locale;
    language.dispatchEvent(new ready.window.Event('change'));
    assert.equal(doc.documentElement.lang, locale);
    for (const [index, device] of ['iphone', 'ipad'].entries()) {
      const card = doc.querySelector('[data-apple-device="' + device + '"]');
      const link = card.querySelector('.apple-actions a');
      assert.equal(link.href, 'https://testflight.apple.com/join/AbCd1234');
      assert.equal(link.textContent, expected[index]);
      assert.equal(card.querySelector('p').hidden, true);
    }
  }
  const {dom:absent} = await page(false);
  const {dom:failed} = await page('error');
  for (const [dom, error] of [[absent, false], [failed, true]]) {
    for (const card of dom.window.document.querySelectorAll('[data-apple-channel]')) {
      assert.equal(card.querySelectorAll('.apple-actions a').length, 0);
      assert.equal(card.querySelector('a[data-i18n="open"]').href, 'https://certifications.asodya.com/');
      assert.equal(card.querySelector('p').hidden, false);
      assert.equal(card.querySelectorAll('[aria-disabled]').length, 0);
      assert.match(card.querySelector('[data-official-status]').textContent,
        error ? /Unable to check/ : /channel is not available yet/ );
    }
  }
  assert.equal(requests.filter(url => url.endsWith('/ios/manual.ipa')).length, 1);
  assert.equal(requests.filter(url => url.endsWith('/macos/development.zip')).length, 1);
  for (const [locale, expected] of Object.entries({
    en:['Download IPA (manual installation)','Download Mac test ZIP','How to install'],
    pt:['Baixar IPA (instalação manual)','Baixar ZIP de teste para Mac','Como instalar'],
    th:['ดาวน์โหลด IPA (ติดตั้งด้วยตนเอง)','ดาวน์โหลด ZIP ทดสอบสำหรับ Mac','วิธีติดตั้ง']
  })) {
    language.value = locale;language.dispatchEvent(new ready.window.Event('change'));
    for (const block of doc.querySelectorAll('[data-manual-file]')) {
      const ios = block.dataset.manualFile === 'ios';
      const link = block.querySelector('.button');
      assert.equal(link.textContent, expected[ios ? 0 : 1]);
      assert.equal(link.href, 'https://api.asodya.com/apps/certifications/v1/downloads/' + (ios ? 'ios/manual.ipa' : 'macos/development.zip'));
      assert.equal(link.hasAttribute('aria-disabled'), false);
      assert.notEqual(block.querySelector('[data-manual-status]').textContent, doc.querySelector('[data-i18n=checking]')?.textContent || 'Checking availability…');
      const help = block.querySelector('[data-install-platform]');
      assert.equal(help.textContent, expected[2]);help.click();
      assert.equal(doc.querySelector('#panel-' + (ios ? 'ios' : 'macos')).hidden, false);
      assert.equal(doc.querySelector('[data-tab=' + (ios ? 'ios' : 'macos') + ']').getAttribute('aria-selected'), 'true');
    }
    for (const el of doc.querySelectorAll('[data-i18n]')) assert.ok(el.textContent.trim(), el.dataset.i18n);
  }
  for (const dom of [absent, failed]) {
    for (const block of dom.window.document.querySelectorAll('[data-manual-file]')) {
      assert.ok(block.querySelector('.button').hasAttribute('href'), 'manual file remains separate from official channel status');
    }
  }
  for (const failure of ['missing', 'wrong']) {
    const result = await page(false, failure);
    for (const block of result.dom.window.document.querySelectorAll('[data-manual-file]')) {
      assert.equal(block.querySelector('.button').hasAttribute('href'), false);
      assert.equal(block.querySelector('[data-manual-retry]').hidden, false);
    }
    result.setManual('ready');
    result.dom.window.document.querySelector('[data-manual-file=ios] [data-manual-retry]').click();
    await new Promise(resolve => setTimeout(resolve, 20));
    assert.ok(result.dom.window.document.querySelector('[data-manual-file=ios] .button').hasAttribute('href'));
    result.dom.window.close();
  }
  for (const [agent,touch,expected] of [
    ['iPhone OS 18_5',5,'ios'], ['Macintosh; Intel Mac OS X',5,'ios'],
    ['Macintosh; Intel Mac OS X',0,'macos'], ['Linux; Android 15',5,'android'],
    ['X11; Linux x86_64',0,'linux'], ['Windows NT 10.0',0,'browser']
  ]) {
    const {dom} = await page(false,'ready',{agent,touch});
    assert.equal(dom.window.document.querySelector('[aria-selected=true]').dataset.tab,expected);
    dom.window.close();
  }
  assert.equal(doc.querySelectorAll('a[href*="github.com"]').length, 0, 'binary links use the gateway');
  ready.window.close(); absent.window.close(); failed.window.close();
  console.log('Download page: five platforms, independent manual files, fixed gateway/HEAD integrity, help, retry, EN/PT/TH and official states passed');
})().catch(error => { console.error(error); process.exitCode = 1; });
