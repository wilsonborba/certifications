"""Actual hosted simulator launch/cold+warm link captures; no production account."""
import json
import os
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
        run(['xcrun', 'simctl', 'install', identifier, str(ROOT / 'build/ios/iphonesimulator/Runner.app')])
        run(['xcrun', 'simctl', 'launch', identifier, 'com.asodya.certifications'])
        time.sleep(15)
        run(['xcrun', 'simctl', 'io', identifier, 'screenshot', str(OUTPUT / (family + '-signed-out.png'))])
        run(['xcrun', 'simctl', 'openurl', identifier, 'asodya-certifications://open/v1/studies/00000000-0000-4000-8000-000000000079'])
        time.sleep(3)
        run(['xcrun', 'simctl', 'io', identifier, 'screenshot', str(OUTPUT / (family + '-warm-study-link.png'))])
        run(['xcrun', 'simctl', 'terminate', identifier, 'com.asodya.certifications'])
        run(['xcrun', 'simctl', 'openurl', identifier, 'asodya-certifications://open/v1/studies/00000000-0000-4000-8000-000000000079'])
        time.sleep(5)
        run(['xcrun', 'simctl', 'io', identifier, 'screenshot', str(OUTPUT / (family + '-cold-study-link.png'))])
        chosen.append({'family': family, 'device': device['name'], 'actual_launch': True, 'cold_warm_os_url_delivery': True, 'authenticated_flow_tested': False, 'universal_association_verified': False})
    finally:
        subprocess.run(['xcrun', 'simctl', 'shutdown', identifier], timeout=30, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
(OUTPUT / 'simulator-smoke.json').write_text(json.dumps(chosen, indent=2) + '\n')
