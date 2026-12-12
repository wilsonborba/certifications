#!/usr/bin/env bash
set -euo pipefail
SOURCE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec python3 - "$SOURCE_DIR" <<'PY'
import grp,os,pathlib,pwd,re,shutil,stat,subprocess,sys,tempfile
source=pathlib.Path(sys.argv[1]);uid=os.geteuid()
def report_error(error_type,error,traceback):
 print('Certifications installer: '+str(error),file=sys.stderr)
sys.excepthook=report_error
def fail(message):raise RuntimeError(message)
def private_group(gid):
 try:
  members=set(grp.getgrgid(gid).gr_mem)
  members.update(user.pw_name for user in pwd.getpwall() if user.pw_gid==gid)
  return members <= {pwd.getpwuid(uid).pw_name}
 except KeyError:return False
def private_ancestor(folder):
 for parent in folder.parents:
  info=parent.stat()
  if info.st_uid==uid and not stat.S_IMODE(info.st_mode)&0o077:return True
 return False
if uid==0:fail('Run the Certifications installer as your ordinary desktop user, without sudo.')
base=pathlib.Path(os.environ.get('XDG_DATA_HOME',str(pathlib.Path.home()/'.local/share')))/'certifications'
bin_dir=pathlib.Path(os.environ.get('XDG_BIN_HOME',str(pathlib.Path.home()/'.local/bin')))
desktop_dir=pathlib.Path(os.environ.get('XDG_DATA_HOME',str(pathlib.Path.home()/'.local/share')))/'applications'
for folder in (base,bin_dir,desktop_dir):
 if not folder.is_absolute() or any(c in str(folder) for c in '\n\r%'):fail('Installation paths must be absolute and contain no line breaks or percent characters.')
 if folder.is_symlink():fail('An installation directory is a symbolic link; it was not changed.')
 folder.mkdir(parents=True,exist_ok=True)
 info=folder.stat()
 mode=stat.S_IMODE(info.st_mode)
 if info.st_uid!=uid or mode&0o002:fail('Installation directories must be owned by this user and not writable by everyone.')
 if mode&0o020 and not (private_group(info.st_gid) or private_ancestor(folder)):fail('A group-writable installation directory must use your private user group or be inside a private user directory.')
app=base/'app';launcher=bin_dir/'certifications';desktop=desktop_dir/'com.asodya.certifications.desktop'
if not (source/'certifications').is_file() or not os.access(source/'certifications',os.X_OK):fail('Run this installer from the extracted Certifications application directory.')
library_env={**os.environ,'LD_LIBRARY_PATH':str(source/'lib'),'LC_ALL':'C'}
missing=set();missing_versions=set()
for binary in [source/'certifications',*(source/'lib').glob('*.so')]:
 if binary.is_file():
  with binary.open('rb') as elf:magic=elf.read(4)
  if magic==b'\x7fELF':
   if shutil.which('ldd') is None:fail('ldd is required to check Linux application libraries.')
   libraries=subprocess.run(['ldd',str(binary)],capture_output=True,text=True,env=library_env)
   output=libraries.stdout+libraries.stderr
   names=set(re.findall(r'^\s*(\S+)\s+=>\s+not found\s*$',output,re.MULTILINE))
   versions=set(re.findall(r'''version [`'"]([^`'"]+)[`'"] not found''',output))
   missing.update(names)
   missing_versions.update(versions)
   if (libraries.returncode or 'not found' in output) and not (names or versions):fail('Could not inspect Linux dependencies for '+binary.name+'. '+output.strip())
if missing or missing_versions:
 details=[]
 if missing:details.append('missing libraries: '+', '.join(sorted(missing)))
 if missing_versions:details.append('missing symbol versions: '+', '.join(sorted(missing_versions)))
 advice=' Install the matching system packages and retry, or use Certifications in your browser.'
 if 'libjvm.so' in missing:advice+=' libjvm.so is provided by a compatible Java runtime.'
 fail('Required Linux dependencies are unavailable ('+'; '.join(details)+').'+advice)
if app.is_symlink():fail('The application destination is a symbolic link; it was not changed.')
if launcher.exists() or launcher.is_symlink():
 if not launcher.is_symlink() or launcher.resolve(strict=False)!=(app/'certifications').resolve(strict=False):fail('The launcher path is already used by another file; it was not changed.')
if desktop.is_symlink():fail('The desktop entry is a symbolic link; it was not changed.')
def quoted_exec(value):
 result='"'
 for char in str(value):
  result+=('\\'*4 if char=='\\' else '\\'*2+char if char in '"$`' else char)
 return result+'"'
def icon_value(value):return str(value).replace('\\','\\\\').replace(' ','\\s')
def temporary_file(folder,data):
 fd,name=tempfile.mkstemp(prefix='.certifications-',dir=folder)
 with os.fdopen(fd,'w') as f:f.write(data)
 os.chmod(name,0o644)
 return pathlib.Path(name)
old_desktop=desktop.read_text() if desktop.exists() else None
had_launcher=launcher.is_symlink();new_link=None;new_desktop=None;activated=False;success=False
with tempfile.TemporaryDirectory(prefix='.install-',dir=base) as work:
 work=pathlib.Path(work);stage=work/'app';backup=work/'previous-app'
 try:
  shutil.copytree(source,stage)
  if not (stage/'icon.png').is_file():fail('The application icon is missing.')
  fd,name=tempfile.mkstemp(prefix='.certifications-',dir=bin_dir);os.close(fd);os.unlink(name)
  new_link=pathlib.Path(name);new_link.symlink_to(app/'certifications')
  entry='[Desktop Entry]\nType=Application\nName=Certifications\nComment=Create and take study quizzes\nExec='+quoted_exec(launcher)+'\nIcon='+icon_value(app/'icon.png')+'\nTerminal=false\nCategories=Education;\n'
  new_desktop=temporary_file(desktop_dir,entry)
  if app.exists():os.replace(app,backup)
  os.replace(stage,app);activated=True
  os.replace(new_link,launcher);new_link=None
  os.replace(new_desktop,desktop);new_desktop=None
  success=True
 finally:
  if not success:
   if activated and app.exists():shutil.rmtree(app)
   if backup.exists():os.replace(backup,app)
   if not had_launcher and launcher.is_symlink() and launcher.resolve(strict=False)==(app/'certifications').resolve(strict=False):launcher.unlink()
   if old_desktop is None:
    if desktop.is_file() and not desktop.is_symlink():desktop.unlink()
   elif activated:os.replace(temporary_file(desktop_dir,old_desktop),desktop)
  for item in (new_link,new_desktop):
   if item is not None and (item.exists() or item.is_symlink()):item.unlink()
print('Installed Certifications. Start it from your applications menu.')
PY
