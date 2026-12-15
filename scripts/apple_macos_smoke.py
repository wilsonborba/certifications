"""Normal app launch and OS Keychain smoke, with no production credentials."""
import json
from pathlib import Path
import shutil
import subprocess
import time

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / '.cache/apple-build'
APP = ROOT / 'build/macos/Build/Products/Release/Certifications.app'
PRODUCTION = OUTPUT / 'production-macos.app'


def run(arguments, timeout=120):
    subprocess.run(arguments, check=True, timeout=timeout)


shutil.copytree(APP, PRODUCTION, symlinks=True)
run(['open', '-n', str(PRODUCTION)])
time.sleep(15)
run(['screencapture', '-x', str(OUTPUT / 'macOS-signed-out.png')])
run(['swift', str(ROOT / 'scripts/apple_ocr.swift'), str(OUTPUT / 'macOS-signed-out.png'), 'Certifications'])
subprocess.run(['pkill', '-x', 'Certifications'], check=False)
run(['flutter', 'build', 'macos', '--release', '--target=test/fixtures/apple_link_probe.dart'], timeout=1200)
run(['codesign', '--force', '--deep', '--sign', '-', '--entitlements', 'macos/Runner/Release.entitlements', str(APP)])
for phase in ['first', 'relaunch']:
    run(['open', '-n', str(APP)])
    time.sleep(10)
    picture = OUTPUT / ('macOS-' + phase + '-keychain.png')
    run(['screencapture', '-x', str(picture)])
    run(['swift', str(ROOT / 'scripts/apple_ocr.swift'), str(picture), 'QA KEYCHAIN ROUNDTRIP VERIFIED'])
    subprocess.run(['pkill', '-x', 'Certifications'], check=False)
    time.sleep(2)
(OUTPUT / 'macos-smoke.json').write_text(json.dumps({
    'production_app_launch': True,
    'keychain_roundtrip': True,
    'probe_uses_anonymous_http_double': True,
    'authenticated_flow_tested': False,
    'prepared_study_runtime_tested': False,
}, indent=2) + '\n')
