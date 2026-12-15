/* Reviewed user-side installation files. Official Apple channels are independent. */
(function (root) {
  'use strict';
  const releases = Object.freeze({
    ios: Object.freeze({path:'/apps/certifications/v1/downloads/ios/manual.ipa', size:15631124,
      sha256:'e99aaeec8601f4983ca239deca365b35cb407ba9bf112c8687367170b7932d7f'}),
    macos: Object.freeze({path:'/apps/certifications/v1/downloads/macos/development.zip', size:27980852,
      sha256:'0f60355ffbec37c4cad7cd1cf5e12c459d64b2f9e4129bf2495f7a683851089b'})
  });
  function resolve(platform, response) {
    const release = releases[platform];
    if (!release || response.status !== 200 ||
        response.headers.get('content-length') !== String(release.size) ||
        response.headers.get('x-content-sha256')?.toLowerCase() !== release.sha256) {
      throw new Error('Manual release unavailable or integrity metadata mismatch');
    }
    return {href:'https://api.asodya.com'+release.path, size:release.size, sha256:release.sha256};
  }
  root.CertificationsManualChannels = {releases, resolve};
  if (typeof module !== 'undefined') module.exports = {releases, resolve};
})(globalThis);
