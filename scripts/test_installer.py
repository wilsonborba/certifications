#!/usr/bin/env python3
"""Isolated normal-user install, repeat, integrity and archive-safety checks."""
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]
META='https://api.asodya.com/apps/certifications/v1/downloads/linux-x64'
BYTES=META+'/tar.gz'

@unittest.skipIf(os.geteuid()==0,'Run the installer tests as an ordinary user.')
class InstallerTest(unittest.TestCase):
 def setUp(self):
  cache=ROOT/'.cache';cache.mkdir(exist_ok=True)
  self.temp=tempfile.TemporaryDirectory(prefix='installer-qa-',dir=cache)
  self.root=Path(self.temp.name);self.shims=self.root/'bin';self.shims.mkdir()
  self.env={**os.environ,'XDG_DATA_HOME':str(self.root/'data with spaces'),
   'XDG_BIN_HOME':str(self.root/'user bin'),'XDG_CACHE_HOME':str(self.root/'cache'),
   'PATH':str(self.shims)+os.pathsep+os.environ['PATH'],'CERT_INSTALL_FIXTURE':str(self.root)}
  self.archive=self.root/'release.tar.gz';self.metadata=self.root/'metadata.json'
  shim=self.shims/'curl';shim.write_text('''#!/usr/bin/env python3
import os,pathlib,shutil,sys
args=sys.argv[1:];root=pathlib.Path(os.environ['CERT_INSTALL_FIXTURE'])
assert args[args.index('--proto')+1]=='=https'
assert args[args.index('--proto-redir')+1]=='=https'
url=args[-1];output=args[args.index('--output')+1]
with (root/'requests.log').open('a') as log:log.write(url+'\\n')
if url=='''+repr(META)+''':source=root/'metadata.json'
elif url=='''+repr(BYTES)+''':source=root/'release.tar.gz'
else:raise SystemExit('Unexpected download URL')
shutil.copyfile(source,output)
''');shim.chmod(0o755)
  self.make_archive();self.set_metadata()
 def tearDown(self):self.temp.cleanup()
 def make_archive(self,extra=None,elf=False):
  with tarfile.open(self.archive,'w:gz') as tar:
   files={'certifications/certifications':b'#!/bin/sh\nexit 0\n',
    'certifications/icon.png':b'private fixture icon',
    'certifications/install.sh':(ROOT/'scripts/install_linux.sh').read_bytes(),
    'certifications/linux_installer.py':(ROOT/'scripts/linux_installer.py').read_bytes(),
    'certifications/data/flutter_assets/version.json':json.dumps({'version':'2.1.0','build_number':'5'}).encode()}
   if elf:files['certifications/certifications']=b'\x7fELFdependency-check-fixture'
   for name,data in files.items():
    entry=tarfile.TarInfo(name);entry.size=len(data);entry.mode=0o755 if not name.endswith('.png') else 0o644;tar.addfile(entry,io.BytesIO(data))
   if extra:
    entry=tarfile.TarInfo(extra)
    if extra.endswith('link'):entry.type=tarfile.SYMTYPE;entry.linkname='/etc/passwd';tar.addfile(entry)
    else:entry.size=1;tar.addfile(entry,io.BytesIO(b'x'))
 def set_metadata(self,**changes):
  m={'version':'2.1.0','build_number':5,'sha256':hashlib.sha256(self.archive.read_bytes()).hexdigest(),
   'size_bytes':self.archive.stat().st_size,'filename':'certifications-linux-x64.tar.gz',
   'download_url':'/apps/certifications/v1/downloads/linux-x64/tar.gz'}
  m.update(changes);self.metadata.write_text(json.dumps(m))
 def run_installer(self,umask=-1):return subprocess.run(['bash',str(ROOT/'web/install.sh')],env=self.env,text=True,capture_output=True,timeout=30,umask=umask)
 def test_user_owned_0775_directories_and_umask_0002_install_and_reinstall(self):
  data=Path(self.env['XDG_DATA_HOME']);binary=Path(self.env['XDG_BIN_HOME'])
  directories=[data,data/'certifications',data/'applications',binary]
  for folder in directories:folder.mkdir(parents=True,exist_ok=True);folder.chmod(0o775)
  for _ in range(2):
   result=self.run_installer(umask=0o002);self.assertEqual(result.returncode,0,result.stderr)
   self.assertNotIn('Traceback',result.stderr)
   for folder in directories:self.assertEqual(folder.stat().st_mode&0o777,0o775)
  self.assertTrue((binary/'certifications').is_symlink())
 def test_desktop_uri_handler_is_discoverable_without_changing_browser_defaults(self):
  result=self.run_installer();self.assertEqual(result.returncode,0,result.stderr)
  desktop=Path(self.env['XDG_DATA_HOME'])/'applications/com.asodya.certifications.desktop'
  self.assertIn('MimeType=x-scheme-handler/asodya-certifications;',desktop.read_text())
  self.assertIn(' %u\n',desktop.read_text())
  env={**self.env,'HOME':str(self.root),'XDG_CONFIG_HOME':str(self.root/'config'),
       'XDG_DATA_DIRS':str(self.root/'system-data'),'XDG_CURRENT_DESKTOP':'X-Generic'}
  if shutil.which('xdg-mime') and shutil.which('update-desktop-database'):
   query=subprocess.run(['xdg-mime','query','default','x-scheme-handler/asodya-certifications'],env=env,text=True,capture_output=True,timeout=10)
   self.assertEqual(query.stdout.strip(),'com.asodya.certifications.desktop')
  self.assertFalse((self.root/'config/mimeapps.list').exists())
 def test_unsafe_directory_is_rejected_with_concise_error(self):
  data=Path(self.env['XDG_DATA_HOME']);base=data/'certifications';base.mkdir(parents=True);base.chmod(0o777)
  result=self.run_installer();self.assertNotEqual(result.returncode,0)
  self.assertIn('not writable by everyone',result.stderr);self.assertNotIn('Traceback',result.stderr)
  self.assertEqual(base.stat().st_mode&0o777,0o777);self.assertFalse((base/'app').exists())
 def test_symlink_destination_and_unsafe_path_are_not_changed(self):
  target=self.root/'unrelated';target.mkdir();binary=Path(self.env['XDG_BIN_HOME']);binary.symlink_to(target,target_is_directory=True)
  result=self.run_installer();self.assertNotEqual(result.returncode,0)
  self.assertIn('symbolic link',result.stderr);self.assertNotIn('Traceback',result.stderr)
  self.assertEqual(list(target.iterdir()),[]);binary.unlink()
  self.env['XDG_BIN_HOME']=str(self.root/'invalid%path')
  result=self.run_installer();self.assertNotEqual(result.returncode,0);self.assertNotIn('Traceback',result.stderr)
  self.assertFalse(Path(self.env['XDG_BIN_HOME']).exists())
 def test_clean_and_repeat_install_preserve_user_data_and_remove_old_bundle(self):
  first=self.run_installer();self.assertEqual(first.returncode,0,first.stderr)
  app=Path(self.env['XDG_DATA_HOME'])/'certifications/app';self.assertTrue((app/'certifications').is_file())
  launcher=Path(self.env['XDG_BIN_HOME'])/'certifications';self.assertTrue(launcher.is_symlink())
  user_data=app.parent/'saved-study.json';user_data.write_text('private fixture saved study')
  (app/'obsolete-library').write_text('stale release file')
  second=self.run_installer();self.assertEqual(second.returncode,0,second.stderr)
  self.assertFalse((app/'obsolete-library').exists());self.assertEqual(user_data.read_text(),'private fixture saved study')
  desktop=Path(self.env['XDG_DATA_HOME'])/'applications/com.asodya.certifications.desktop'
  self.assertIn('Name=Certifications',desktop.read_text())
  if shutil.which('desktop-file-validate'):
   check=subprocess.run(['desktop-file-validate',str(desktop)],capture_output=True,text=True)
   self.assertEqual(check.returncode,0,check.stderr+check.stdout)
  self.assertEqual((self.root/'requests.log').read_text().splitlines(),[META,BYTES,META,BYTES])
 def test_size_and_checksum_mismatch_install_nothing(self):
  for changes in [{'size_bytes':self.archive.stat().st_size+1},{'sha256':'0'*64}]:
   self.set_metadata(**changes);result=self.run_installer();self.assertNotEqual(result.returncode,0)
   self.assertFalse((Path(self.env['XDG_DATA_HOME'])/'certifications/app').exists())
 def test_untrusted_metadata_cannot_choose_a_download_or_execute(self):
  for changes in [{'download_url':'https://untrusted.invalid/package'}, {'size_bytes':True}, {'version':'2.1.0; echo unsafe'}]:
   self.set_metadata(**changes);result=self.run_installer();self.assertNotEqual(result.returncode,0)
   self.assertFalse((Path(self.env['XDG_DATA_HOME'])/'certifications/app').exists())
 def test_traversal_links_and_duplicate_paths_rejected_before_installer(self):
  for name in ['certifications/../../escape','certifications/escape-link','certifications/certifications']:
   self.make_archive(name);self.set_metadata();result=self.run_installer();self.assertNotEqual(result.returncode,0)
   self.assertFalse((Path(self.env['XDG_DATA_HOME'])/'certifications/app').exists())
   self.assertFalse((self.root/'escape').exists())
 def test_existing_unrelated_launcher_is_not_overwritten(self):
  target=Path(self.env['XDG_BIN_HOME']);target.mkdir();launcher=target/'certifications';launcher.write_text('unrelated file')
  result=self.run_installer();self.assertNotEqual(result.returncode,0);self.assertEqual(launcher.read_text(),'unrelated file')
 def test_missing_soname_and_zero_exit_symbol_version_are_reported(self):
  self.make_archive(elf=True);self.set_metadata()
  for message,expected in [('libfixture_missing.so => not found\n','libfixture_missing.so'),("libc.so.6: version 'GLIBC_9.99' not found (required by fixture)\n",'GLIBC_9.99')]:
   shim=self.shims/'ldd';shim.write_text('#!/usr/bin/env python3\nimport os,sys\nassert os.environ["LC_ALL"]=="C"\nassert os.environ["LD_LIBRARY_PATH"].endswith("/certifications/lib")\nprint('+repr(message)+')\nsys.exit(0)\n');shim.chmod(0o755)
   self.env['LC_ALL']='fr_FR.UTF-8';self.env['LD_LIBRARY_PATH']='/unrelated/caller/path'
   result=self.run_installer();self.assertNotEqual(result.returncode,0)
   self.assertIn(expected,result.stderr);self.assertNotIn('Traceback',result.stderr);self.assertNotIn('Java runtime',result.stderr)
   self.assertFalse((Path(self.env['XDG_DATA_HOME'])/'certifications/app').exists())
if __name__=='__main__':unittest.main(verbosity=2)
