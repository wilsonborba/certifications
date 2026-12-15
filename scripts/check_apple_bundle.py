"""Verify every packaged Mach-O slice and record its actual link dependencies."""
import argparse
import json
from pathlib import Path
import subprocess

parser = argparse.ArgumentParser()
parser.add_argument('bundle', type=Path)
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
magics = {bytes.fromhex(value) for value in ['feedface','feedfacf','cefaedfe','cffaedfe','cafebabe','bebafeca','cafebabf','bfbafeca']}
rows = []
for path in sorted(args.bundle.rglob('*')):
    if not path.is_file() or path.is_symlink():
        continue
    with path.open('rb') as source:
        magic = source.read(4)
    if magic not in magics:
        continue
    architectures = subprocess.check_output(['lipo','-archs',str(path)], text=True).strip().split()
    if not {'arm64','x86_64'}.issubset(architectures):
        raise SystemExit('Universal bundle has an incomplete binary: ' + str(path.relative_to(args.bundle)))
    dependencies = subprocess.check_output(['otool','-L',str(path)], text=True)
    linked = [line.strip() for line in dependencies.splitlines() if line.startswith('\t')]
    if any('/.cache/' in line or '/Users/' in line for line in linked):
        raise SystemExit('A packaged binary links to a build directory')
    load_commands = subprocess.check_output(['otool', '-l', str(path)], text=True)
    lines = load_commands.splitlines()
    runpaths = [lines[index + 2].strip().split(' (offset')[0].removeprefix('path ') for index, line in enumerate(lines) if line.strip() == 'cmd LC_RPATH']
    if any('/.cache/' in value or '/Users/' in value for value in runpaths):
        raise SystemExit('A packaged binary has a build-directory runtime search path')
    rows.append({'runpaths': runpaths, 'file':str(path.relative_to(args.bundle)),'architectures':architectures,'dependencies':linked})
if not rows:
    raise SystemExit('The application contains no Mach-O binaries')
args.output.write_text(json.dumps(rows,indent=2)+'\n')
print('Verified universal Mach-O binaries:', len(rows))
