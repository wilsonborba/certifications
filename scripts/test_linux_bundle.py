#!/usr/bin/env python3
"""Compile real ELF siblings, delete their producer tree, package and install."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile
import unittest

from check_linux_bundle import check_bundle

ROOT = Path(__file__).resolve().parents[1]
META = 'https://api.asodya.com/apps/certifications/v1/downloads/linux-x64'


@unittest.skipIf(os.geteuid() == 0 or not shutil.which('cc'), 'Requires an ordinary user and a C compiler.')
class RelocatedBundleTest(unittest.TestCase):
    def setUp(self):
        cache = ROOT / '.cache'
        cache.mkdir(exist_ok=True)
        self.temp = tempfile.TemporaryDirectory(prefix='relocation-', dir=cache)
        self.root = Path(self.temp.name)
        self.producer = self.root / 'producer-build'
        self.producer.mkdir()
        bundle = self.producer / 'bundle'
        library = bundle / 'lib'
        library.mkdir(parents=True)
        self.clean_env = {k: v for k, v in os.environ.items() if k != 'LD_LIBRARY_PATH'}
        engine = self.producer / 'engine.c'
        engine.write_text('int fixture_engine(void) { return 42; }\n')
        plugin = self.producer / 'plugin.c'
        plugin.write_text('extern int fixture_engine(void); int fixture_plugin(void) { return fixture_engine(); }\n')
        app = self.producer / 'app.c'
        app.write_text('extern int fixture_plugin(void); int main(void) { return fixture_plugin() != 42; }\n')
        for command in [
            ['cc', '-shared', '-fPIC', str(engine), '-Wl,-soname,libflutter_linux_gtk.so', '-o', str(library / 'libflutter_linux_gtk.so')],
            ['cc', '-shared', '-fPIC', str(plugin), '-L' + str(library), '-lflutter_linux_gtk', '-Wl,-soname,liburl_launcher_linux_plugin.so', '-Wl,-rpath,$ORIGIN', '-o', str(library / 'liburl_launcher_linux_plugin.so')],
            ['cc', str(app), '-L' + str(library), '-lurl_launcher_linux_plugin', '-Wl,-rpath,$ORIGIN/lib', '-Wl,-rpath-link,' + str(library), '-o', str(bundle / 'certifications')],
        ]:
            subprocess.run(command, check=True, capture_output=True)
        assets = bundle / 'data/flutter_assets'
        assets.mkdir(parents=True)
        (assets / 'version.json').write_text(json.dumps({'version': '2.1.0', 'build_number': '5'}))
        self.bundle = self.root / 'relocated release'
        shutil.move(bundle, self.bundle)
        shutil.rmtree(self.producer)

    def tearDown(self):
        self.temp.cleanup()

    def test_sibling_plugins_resolve_without_producer_or_library_environment(self):
        self.assertFalse(self.producer.exists())
        self.assertEqual(check_bundle(self.bundle), 3)
        subprocess.run([str(self.bundle / 'certifications')], env=self.clean_env, check=True)
        result = subprocess.run(['ldd', str(self.bundle / 'lib/liburl_launcher_linux_plugin.so')], env=self.clean_env, text=True, capture_output=True, check=True)
        self.assertNotIn('not found', result.stdout + result.stderr)
        self.assertNotIn(str(self.producer), result.stdout + result.stderr)
        self.assertIn(str(self.bundle / 'lib/libflutter_linux_gtk.so'), result.stdout)

    def test_package_and_hosted_installer_use_the_relocated_real_elf_bundle(self):
        dist = self.root / 'dist'
        env = {**self.clean_env, 'CERTIFICATIONS_LINUX_BUNDLE': str(self.bundle), 'CERTIFICATIONS_DIST_DIR': str(dist)}
        subprocess.run(['bash', str(ROOT / 'scripts/package_linux_app.sh')], env=env, check=True, capture_output=True)
        archive = dist / 'certifications-linux-x64.tar.gz'
        extracted = self.root / 'extracted'
        with tarfile.open(archive) as tar:
            tar.extractall(extracted, filter='data')
        direct_data = self.root / 'direct data'
        direct_bin = self.root / 'direct bin'
        subprocess.run([str(extracted / 'certifications/install.sh')], env={**self.clean_env, 'XDG_DATA_HOME': str(direct_data), 'XDG_BIN_HOME': str(direct_bin)}, umask=0o002, check=True, capture_output=True)
        subprocess.run([str(direct_bin / 'certifications')], env=self.clean_env, check=True)
        metadata = self.root / 'metadata.json'
        metadata.write_text(json.dumps({'version': '2.1.2', 'build_number': 7, 'sha256': hashlib.sha256(archive.read_bytes()).hexdigest(), 'size_bytes': archive.stat().st_size, 'filename': archive.name, 'download_url': '/apps/certifications/v1/downloads/linux-x64/tar.gz'}))
        shim_dir = self.root / 'shim'
        shim_dir.mkdir()
        shim = shim_dir / 'curl'
        shim.write_text('#!/usr/bin/env python3\nimport pathlib,shutil,sys\na=sys.argv[1:]\nurl=a[-1]\nsource=' + repr(str(metadata)) + ' if url==' + repr(META) + ' else ' + repr(str(archive)) + ' if url==' + repr(META + '/tar.gz') + ' else None\nassert source is not None\nshutil.copyfile(source,a[a.index("--output")+1])\n')
        shim.chmod(0o755)
        hosted_bin = self.root / 'hosted bin'
        result = subprocess.run(['bash', str(ROOT / 'web/install.sh')], env={**self.clean_env, 'PATH': str(shim_dir) + os.pathsep + os.environ['PATH'], 'XDG_DATA_HOME': str(self.root / 'hosted data'), 'XDG_BIN_HOME': str(hosted_bin), 'XDG_CACHE_HOME': str(self.root / 'cache')}, umask=0o002, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        subprocess.run([str(hosted_bin / 'certifications')], env=self.clean_env, check=True)

    def test_package_rejects_an_absolute_producer_runpath(self):
        plugin = self.bundle / 'lib/liburl_launcher_linux_plugin.so'
        source = self.root / 'bad.c'
        source.write_text('extern int fixture_engine(void); int fixture_plugin(void) { return fixture_engine(); }')
        subprocess.run(['cc', '-shared', '-fPIC', str(source), '-L' + str(self.bundle / 'lib'), '-lflutter_linux_gtk', '-Wl,-rpath,' + str(self.producer), '-o', str(plugin)], check=True)
        with self.assertRaisesRegex(RuntimeError, 'sibling bundled libraries'):
            check_bundle(self.bundle / 'lib')


if __name__ == '__main__':
    unittest.main(verbosity=2)
