"""Verify real macOS OS-link delivery with an explicitly anonymous QA entry."""
import json
from pathlib import Path
import shutil
import subprocess
import time

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / '.cache/apple-build'
APP = ROOT / 'build/macos/Build/Products/Release/Certifications.app'
PRODUCTION = OUTPUT / 'production-macos.app'
LINK = 'asodya-certifications://open/v1/studies/00000000-0000-4000-8000-000000000079'


def run(arguments, timeout=120):
    subprocess.run(arguments, check=True, timeout=timeout)


shutil.copytree(APP, PRODUCTION, symlinks=True)
run(['open', '-n', str(PRODUCTION)])
time.sleep(15)
run(['screencapture', '-x', str(OUTPUT / 'macOS-signed-out.png')])
run(['swift', str(ROOT / 'scripts/apple_ocr.swift'), str(OUTPUT / 'macOS-signed-out.png'), 'Certifications'])
subprocess.run(['pkill', '-x', 'Certifications'], check=False)
run(['flutter', 'build', 'macos', '--release', '--target=test/fixtures/apple_link_probe.dart'], timeout=1200)
run(['open', '-n', str(APP)])
time.sleep(8)
for phase in ['warm', 'cold']:
    if phase == 'cold':
        subprocess.run(['pkill', '-x', 'Certifications'], check=False)
        time.sleep(2)
    run(['open', '-a', str(APP), LINK])
    time.sleep(6)
    picture = OUTPUT / ('macOS-' + phase + '-verified-continuation.png')
    run(['screencapture', '-x', str(picture)])
    run(['swift', str(ROOT / 'scripts/apple_ocr.swift'), str(picture), 'QA STUDY ROUTE VERIFIED'])
    run(['swift', str(ROOT / 'scripts/apple_ocr.swift'), str(picture), '00000000-0000-4000-8000-000000000079'])
    run(['swift', str(ROOT / 'scripts/apple_ocr.swift'), str(picture), 'QA KEYCHAIN ROUNDTRIP VERIFIED'])
subprocess.run(['pkill', '-x', 'Certifications'], check=False)
(OUTPUT / 'macos-smoke.json').write_text(json.dumps({
    'production_app_launch': True,
    'cold_warm_os_link_actual_session_gate_path_verified': True,
    'probe_uses_anonymous_http_double': True,
    'authenticated_flow_tested': False,
}, indent=2) + '\n')
