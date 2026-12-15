/* Public release metadata only. No operator URLs or unsigned application paths. */
(function (root) {
  'use strict';
  function resolve(platform, body) {
    const release = body && (body.data ?? body);
    if (!release || release.available !== true) return null;
    if (!/^\d+\.\d+\.\d+$/.test(release.version) || !Number.isSafeInteger(release.build_number) || release.build_number <= 0 || release.platform !== platform) throw new Error('invalid release');
    if (platform === 'ios') {
      const url = new URL(release.install_url);
      const official = release.distribution === 'app_store' ? url.hostname === 'apps.apple.com' && url.pathname.split('/').some(part => /^id\d+$/.test(part)) : release.distribution === 'testflight' && url.hostname === 'testflight.apple.com' && /^\/join\/[A-Za-z0-9]{8}$/.test(url.pathname);
      if (!official || url.protocol !== 'https:' || url.username || url.password || url.port || url.search || url.hash) throw new Error('invalid channel');
      return {href:url.href, label:'iosInstall', version:release.version};
    }
    const expected = '/apps/certifications/v1/downloads/' + platform + '/zip';
    const required = platform === 'macos-arm64' ? 'arm64' : platform === 'macos-x64' ? 'x86_64' : null;
    if (!required || release.distribution !== 'developer_id_notarized' || release.download_path !== expected || !/^[a-f0-9]{64}$/i.test(release.sha256) || !Number.isSafeInteger(release.size_bytes) || release.size_bytes <= 0 || release.size_bytes > 536870912 || !Array.isArray(release.architectures) || !release.architectures.includes(required) || release.architectures.some(value => !['arm64','x86_64'].includes(value))) throw new Error('invalid artifact');
    return {href:'https://api.asodya.com' + expected, label:release.architectures.includes('arm64') && release.architectures.includes('x86_64') ? 'macUniversal' : required === 'arm64' ? 'macArm' : 'macIntel', version:release.version, sha256:release.sha256, size:release.size_bytes};
  }
  root.CertificationsAppleChannels = {resolve};
  if (typeof module !== 'undefined') module.exports = {resolve};
})(globalThis);
