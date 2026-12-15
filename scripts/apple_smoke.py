"""Actual hosted simulator launch/cold+warm link captures; no production account."""
import json
import shutil
from pathlib import Path
import subprocess
import time

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / '.cache/apple-build'
OUTPUT.mkdir(parents=True, exist_ok=True)

def run(arguments, timeout=180):
    return subprocess.check_output(arguments, timeout=timeout, text=True).strip()

payload = json.loads(run(['xcrun', 'simctl', 'list', 'devices', 'available', '--json']))
candidates = [device for values in payload['devices'].values() for device in values if device.get('isAvailable')]
production_app = OUTPUT / 'production-simulator.app'
probe_app = OUTPUT / 'route-probe-simulator.app'
shutil.copytree(ROOT / 'build/ios/iphonesimulator/Runner.app', production_app, symlinks=True)
run(['flutter', 'build', 'ios', '--debug', '--simulator', '--target=test/fixtures/apple_link_probe.dart'], timeout=900)
shutil.copytree(ROOT / 'build/ios/iphonesimulator/Runner.app', probe_app, symlinks=True)
chosen = []
for family in ['iPhone', 'iPad']:
    device = next((item for item in candidates if item['name'].startswith(family)), None)
    if device is None:
        raise RuntimeError('A hosted simulator is unavailable: ' + family)
    identifier = device['udid']
    try:
        if device['state'] != 'Booted':
            run(['xcrun', 'simctl', 'boot', identifier])
        run(['xcrun', 'simctl', 'bootstatus', identifier, '-b'], timeout=300)
        run(['xcrun', 'simctl', 'install', identifier, str(production_app)])
        run(['xcrun', 'simctl', 'launch', identifier, 'com.asodya.certifications'])
        time.sleep(15)
        run(['xcrun', 'simctl', 'io', identifier, 'screenshot', str(OUTPUT / (family + '-signed-out.png'))])
        run(['swift', str(ROOT / 'scripts/apple_ocr.swift'), str(OUTPUT / (family + '-signed-out.png')), 'Certifications'])
        run(['xcrun', 'simctl', 'openurl', identifier, 'asodya-certifications://open/v1/studies/00000000-0000-4000-8000-000000000079'])
        time.sleep(3)
        run(['xcrun', 'simctl', 'io', identifier, 'screenshot', str(OUTPUT / (family + '-warm-study-link.png'))])
        run(['xcrun', 'simctl', 'terminate', identifier, 'com.asodya.certifications'])
        run(['xcrun', 'simctl', 'openurl', identifier, 'asodya-certifications://open/v1/studies/00000000-0000-4000-8000-000000000079'])
        time.sleep(5)
        run(['xcrun', 'simctl', 'io', identifier, 'screenshot', str(OUTPUT / (family + '-cold-study-link.png'))])
        run(['xcrun', 'simctl', 'terminate', identifier, 'com.asodya.certifications'])
        run(['xcrun', 'simctl', 'install', identifier, str(probe_app)])
        run(['xcrun', 'simctl', 'launch', identifier, 'com.asodya.certifications'])
        time.sleep(8)
        for phase in ['warm', 'cold']:
            if phase == 'cold':
                run(['xcrun', 'simctl', 'terminate', identifier, 'com.asodya.certifications'])
            run(['xcrun', 'simctl', 'openurl', identifier, 'asodya-certifications://open/v1/studies/00000000-0000-4000-8000-000000000079'])
            time.sleep(6)
            picture = OUTPUT / (family + '-' + phase + '-verified-continuation.png')
            run(['xcrun', 'simctl', 'io', identifier, 'screenshot', str(picture)])
            run(['swift', str(ROOT / 'scripts/apple_ocr.swift'), str(picture), 'QA STUDY ROUTE VERIFIED'])
            run(['swift', str(ROOT / 'scripts/apple_ocr.swift'), str(picture), '00000000-0000-4000-8000-000000000079'])
        chosen.append({'family': family, 'device': device['name'], 'actual_launch': True, 'cold_warm_os_url_delivery': True, 'actual_session_gate_path_verified': True, 'route_probe_uses_anonymous_http_double': True, 'authenticated_flow_tested': False, 'universal_association_verified': False})
    finally:
        subprocess.run(['xcrun', 'simctl', 'shutdown', identifier], timeout=30, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
(OUTPUT / 'simulator-smoke.json').write_text(json.dumps(chosen, indent=2) + '\n')
