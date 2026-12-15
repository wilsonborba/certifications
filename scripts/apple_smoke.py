"""Normal iPhone/iPad simulator launch and OS Keychain, no credentials."""
import json
from pathlib import Path
import shutil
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
probe_app = OUTPUT / 'storage-probe-simulator.app'
shutil.copytree(ROOT / 'build/ios/iphonesimulator/Runner.app', production_app, symlinks=True)
run(['flutter', 'build', 'ios', '--debug', '--simulator', '--target=test/fixtures/apple_link_probe.dart'], timeout=900)
shutil.copytree(ROOT / 'build/ios/iphonesimulator/Runner.app', probe_app, symlinks=True)
receipts = []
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
        picture = OUTPUT / (family + '-signed-out.png')
        run(['xcrun', 'simctl', 'io', identifier, 'screenshot', str(picture)])
        run(['swift', str(ROOT / 'scripts/apple_ocr.swift'), str(picture), 'Certifications'])
        run(['xcrun', 'simctl', 'terminate', identifier, 'com.asodya.certifications'])
        run(['xcrun', 'simctl', 'install', identifier, str(probe_app)])
        for phase in ['first', 'relaunch']:
            run(['xcrun', 'simctl', 'launch', identifier, 'com.asodya.certifications'])
            time.sleep(10)
            picture = OUTPUT / (family + '-' + phase + '-keychain.png')
            run(['xcrun', 'simctl', 'io', identifier, 'screenshot', str(picture)])
            run(['swift', str(ROOT / 'scripts/apple_ocr.swift'), str(picture), 'QA KEYCHAIN ROUNDTRIP VERIFIED'])
            run(['xcrun', 'simctl', 'terminate', identifier, 'com.asodya.certifications'])
        receipts.append({'family': family, 'device': device['name'], 'production_app_launch': True,
                         'os_keychain_roundtrip': True, 'authenticated_flow_tested': False,
                         'prepared_study_runtime_tested': False})
    finally:
        subprocess.run(['xcrun', 'simctl', 'shutdown', identifier], timeout=30, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
(OUTPUT / 'simulator-smoke.json').write_text(json.dumps(receipts, indent=2) + '\n')
