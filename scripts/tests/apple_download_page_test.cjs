const assert = require('node:assert/strict');
const fs = require('node:fs');
const {JSDOM} = require('jsdom');
const appleScript = fs.readFileSync('web/downloads/apple_channels.js', 'utf8');
const html = fs.readFileSync('web/downloads/index.html', 'utf8').replace(
  '<script src="/downloads/apple_channels.js"></script>', '<script>' + appleScript + '</script>');
const base = {available:true, version:'2.4.0', build_number:18, sha256:'a'.repeat(64),
  size_bytes:1234, distribution:'developer_id_notarized', architectures:['arm64','x86_64']};
async function page(available) {
  const requests = [];
  const dom = new JSDOM(html, {url:'https://certifications.asodya.com/downloads/',
    runScripts:'dangerously', beforeParse(window) {
      window.matchMedia = () => ({matches:false});
      window.fetch = async url => {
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
  return {dom, requests};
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
      assert.equal(card.querySelector('a').href, 'https://certifications.asodya.com/');
      assert.equal(card.querySelector('p').hidden, false);
      assert.equal(card.querySelectorAll('[aria-disabled]').length, 0);
      assert.match(card.querySelector('[role=status]').textContent,
        error ? /Unable to check/ : /No approved installation channel/);
    }
  }
  ready.window.close(); absent.window.close(); failed.window.close();
  console.log('Download page: five platforms, shared verified iOS URL, EN/PT/TH, unavailable/error passed');
})().catch(error => { console.error(error); process.exitCode = 1; });
