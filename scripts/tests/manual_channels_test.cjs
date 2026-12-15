const assert = require('node:assert/strict');
const {releases, resolve} = require('../../web/downloads/manual_channels.js');
for (const platform of ['ios', 'macos']) {
  const release = releases[platform];
  const response = (status, length, sha) => ({status, headers:{get(name) {
    return name === 'content-length' ? length : sha;
  }}});
  const ready = resolve(platform, response(200, String(release.size), release.sha256));
  assert.equal(ready.href, 'https://api.asodya.com' + release.path);
  assert.equal(ready.sha256, release.sha256);
  assert.throws(() => resolve(platform, response(404, String(release.size), release.sha256)));
  assert.throws(() => resolve(platform, response(200, String(release.size + 1), release.sha256)));
  assert.throws(() => resolve(platform, response(200, String(release.size), 'f'.repeat(64))));
  assert.throws(() => resolve(platform, response(200, null, null)));
}
assert.throws(() => resolve('https://arbitrary.example/file', {}));
console.log('Manual channel validation: 13 assertions passed');
