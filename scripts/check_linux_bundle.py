#!/usr/bin/env python3
"""Reject build-tree linker paths and unresolved dependencies before packaging."""
import os
from pathlib import Path
import re
import subprocess
import sys


def check_bundle(bundle):
    bundle = Path(bundle)
    environment = {key: value for key, value in os.environ.items() if key != 'LD_LIBRARY_PATH'}
    environment['LC_ALL'] = 'C'
    checked = 0
    for binary in sorted(bundle.rglob('*')):
        if not binary.is_file():
            continue
        with binary.open('rb') as source:
            if source.read(4) != b'\x7fELF':
                continue
        dynamic = subprocess.check_output(['readelf', '-d', str(binary)], text=True, env=environment)
        paths = []
        for value in re.findall(r'\((?:RUNPATH|RPATH)\).*?\[(.*?)\]', dynamic):
            paths.extend(value.split(':'))
        if binary.name == 'certifications' and paths != ['$ORIGIN/lib']:
            raise RuntimeError('The executable must resolve its bundled lib directory through $ORIGIN/lib.')
        if binary.name.endswith('_plugin.so') and paths != ['$ORIGIN']:
            raise RuntimeError(binary.name + ' must resolve sibling bundled libraries through $ORIGIN only.')
        for path in paths:
            if path == '$ORIGIN' or path.startswith('$ORIGIN/'):
                if '..' not in Path(path).parts:
                    continue
            if binary.name == 'libdartjni.so' and path == '/usr/lib/jvm/default-java/lib/server':
                continue  # System Java runtime, not a producer build directory.
            raise RuntimeError(binary.name + ' has a non-relocatable library search path: ' + path)
        needed = re.findall(r'\(NEEDED\).*?\[(.*?)\]', dynamic)
        if any('/' in name for name in needed):
            raise RuntimeError(binary.name + ' contains an absolute or directory-dependent library reference.')
        result = subprocess.run(['ldd', str(binary)], text=True, capture_output=True, env=environment)
        output = result.stdout + result.stderr
        if result.returncode or 'not found' in output:
            raise RuntimeError('Unresolved dependencies in ' + binary.name + ': ' + output.strip())
        checked += 1
    if not checked:
        raise RuntimeError('The bundle contains no Linux ELF binaries.')
    return checked


if __name__ == '__main__':
    try:
        if len(sys.argv) != 2:
            raise RuntimeError('Usage: check_linux_bundle.py BUNDLE')
        print('Verified relocatable Linux ELF dependencies:', check_bundle(sys.argv[1]))
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        print('Linux package check: ' + str(error), file=sys.stderr)
        raise SystemExit(1)
