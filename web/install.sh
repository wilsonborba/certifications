#!/usr/bin/env bash
set -euo pipefail

fail() { printf 'Certifications installer: %s\n' "$*" >&2; exit 1; }
[[ ${EUID:-$(id -u)} -ne 0 ]] || fail 'Run as your ordinary desktop user, without sudo.'
[[ $(uname -s) == Linux && $(uname -m) == x86_64 ]] || fail 'This installer supports 64-bit x86 Linux. Use the website for other platforms.'
for dependency in curl python3; do command -v "$dependency" >/dev/null || fail "$dependency is required."; done
[[ $# -eq 0 ]] || fail 'This installer accepts no options; it installs the active Linux release.'
umask 077
cache_base="${XDG_CACHE_HOME:-$HOME/.cache}/certifications/install"
mkdir -p "$cache_base"
install_work="$(mktemp -d "$cache_base/.download.XXXXXX")"
trap 'rm -rf -- "$install_work"' EXIT
readonly api='https://api.asodya.com/apps/certifications/v1'
curl --fail --silent --show-error --proto '=https' --proto-redir '=https' \
  --connect-timeout 20 --max-time 60 --max-filesize 65536 \
  --header 'Cache-Control: no-cache' --output "$install_work/metadata.json" \
  "$api/downloads/linux-x64" || fail 'No active Linux release could be read. Try again later.'
python3 - "$install_work" <<'PY'
import json,pathlib,re,sys
root=pathlib.Path(sys.argv[1]);raw=(root/'metadata.json').read_bytes()
if len(raw)>65536:raise SystemExit('Release metadata is too large.')
m=json.loads(raw)
if isinstance(m,dict):m=m.get('data',m)
if not isinstance(m,dict):raise SystemExit('Invalid release metadata.')
version=m.get('version');size=m.get('size_bytes');digest=m.get('sha256')
if not isinstance(version,str) or not re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+(?:[-+][A-Za-z0-9.-]+)?',version):raise SystemExit('Invalid release version.')
if type(size) is not int or not 0<size<=512*1024*1024:raise SystemExit('Invalid release size.')
if not isinstance(digest,str) or not re.fullmatch(r'[a-fA-F0-9]{64}',digest):raise SystemExit('Invalid release checksum.')
if m.get('download_url')!='/apps/certifications/v1/downloads/linux-x64/tar.gz' or m.get('filename')!='certifications-linux-x64.tar.gz':raise SystemExit('Unexpected release platform.')
(root/'size').write_text(str(size));(root/'version').write_text(version)
PY
release_size="$(cat "$install_work/size")"
curl --fail --silent --show-error --proto '=https' --proto-redir '=https' \
  --connect-timeout 20 --max-time 900 --max-filesize "$release_size" \
  --output "$install_work/release.tar.gz" "$api/downloads/linux-x64/tar.gz" \
  || fail 'The Linux archive could not be downloaded completely.'
python3 - "$install_work" <<'PY'
import hashlib,json,pathlib,shutil,sys,tarfile
root=pathlib.Path(sys.argv[1]);m=json.loads((root/'metadata.json').read_text());m=m.get('data',m)
archive=root/'release.tar.gz'
if archive.stat().st_size!=m['size_bytes']:raise SystemExit('Release size mismatch; nothing was installed.')
h=hashlib.sha256()
with archive.open('rb') as src:
 for chunk in iter(lambda:src.read(1024*1024),b''):h.update(chunk)
if h.hexdigest()!=m['sha256'].lower():raise SystemExit('Release checksum mismatch; nothing was installed.')
unpack=root/'unpack';unpack.mkdir();seen=set()
with tarfile.open(archive,'r:gz') as tar:
 members=[];expanded=0
 for member in tar:
  expanded+=member.size
  if len(members)>=50000 or expanded>2*1024*1024*1024:raise SystemExit('Release archive exceeds extraction limits.')
  members.append(member)
 for member in members:
  path=pathlib.PurePosixPath(member.name)
  if path.is_absolute() or '\\' in member.name or '..' in path.parts or not path.parts or path.parts[0]!='certifications' or str(path) in seen:raise SystemExit('Unsafe release archive path.')
  if not member.isdir() and not member.isfile():raise SystemExit('Release archive links/devices are not allowed.')
  seen.add(str(path))
 for member in members:
  target=unpack.joinpath(*pathlib.PurePosixPath(member.name).parts)
  if member.isdir():target.mkdir(parents=True,exist_ok=True);continue
  target.parent.mkdir(parents=True,exist_ok=True)
  with tar.extractfile(member) as src,target.open('xb') as dst:shutil.copyfileobj(src,dst)
  target.chmod(member.mode&0o755)
app=unpack/'certifications'
if not (app/'install.sh').is_file() or not (app/'certifications').is_file():raise SystemExit('The release is missing its canonical application installer.')
print('Verified Certifications '+m['version']+' (size and SHA-256).')
PY
bash "$install_work/unpack/certifications/install.sh"
