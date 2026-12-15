"""Exercise actual production Simulator app using native OS UI automation."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import time

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / '.cache/ios-signin-evidence'
SOURCE = ROOT / '.cache/production-artifact'
APP_SHA = 'f8e6c60ac59d291f37e0ec942adab60f5186d79a'


def run(arguments, timeout=180):
    return subprocess.check_output(arguments, timeout=timeout, text=True).strip()


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    package = SOURCE / 'certifications-ios-simulator-qa.zip'
    receipt = json.loads(package.with_suffix('.json').read_text())
    actual = hashlib.sha256(package.read_bytes()).hexdigest()
    if receipt['source_sha'] != APP_SHA or receipt['sha256'] != actual or receipt['size_bytes'] != package.stat().st_size:
        raise RuntimeError('Production Simulator artifact does not match its pinned producer')
    extracted = ROOT / '.cache/production-simulator'
    run(['ditto', '-x', '-k', str(package), str(extracted)])
    app = extracted / 'production-simulator.app'
    run(['python3', 'scripts/check_apple_bundle.py', str(app), '--output', str(OUTPUT / 'simulator-binaries.json')])
    devices = json.loads(run(['xcrun', 'simctl', 'list', 'devices', 'available', '--json']))
    candidates = [device for values in devices['devices'].values() for device in values if device.get('isAvailable')]
    results = []
    failures = []
    selected = os.environ.get('CERTIFICATIONS_QA_FAMILY', 'both')
    families = ['iPhone', 'iPad'] if selected == 'both' else [selected]
    if any(value not in ['iPhone', 'iPad'] for value in families):
        raise RuntimeError('Unsupported QA device family')
    for family in families:
        device = next((item for item in candidates if item['name'].startswith(family)), None)
        if device is None:
            failures.append({'family': family, 'error': 'No available simulator'})
            continue
        identifier = device['udid']
        phase = 'boot'
        try:
            print(f'{family}: starting Simulator boot', flush=True)
            if device['state'] != 'Booted':
                run(['xcrun', 'simctl', 'boot', identifier])
            run(['xcrun', 'simctl', 'bootstatus', identifier, '-b'], timeout=600)
            phase = 'install'
            print(f'{family}: boot complete; installing pinned app', flush=True)
            run(['xcrun', 'simctl', 'install', identifier, str(app)])
            phase = 'launch'
            run(['xcrun', 'simctl', 'launch', identifier, 'com.asodya.certifications'])
            time.sleep(15)
            run(['xcrun', 'simctl', 'io', identifier, 'screenshot', str(OUTPUT / ('anonymous-ui-' + family + '.png'))])
            phase = 'native-ui-test'
            print(f'{family}: production app visible; exercising native Sign in', flush=True)
            result = ROOT / '.cache/ios-signin-qa' / (family + '.xcresult')
            log = OUTPUT / (family + '-test.log')
            with log.open('w') as stream:
                subprocess.run(['xcodebuild', 'test', '-project', '.cache/ios-signin-qa/SigninQA.xcodeproj',
                                '-scheme', 'SigninQA', '-destination', 'id=' + identifier,
                                '-derivedDataPath', '.cache/ios-signin-derived', '-resultBundlePath', str(result),
                                '-parallel-testing-enabled', 'NO', '-jobs', '1', 'CODE_SIGNING_ALLOWED=NO'],
                               stdout=stream, stderr=subprocess.STDOUT, check=True, timeout=600)
            results.append({'family': family, 'device': device['name'], 'app_source_sha': APP_SHA,
                            'archive_sha256': actual, 'production_entrypoint': True,
                            'real_os_sign_in_tap': True, 'safari_auth_host_and_form': True,
                            'pending_restored_after_process_relaunch': True, 'pending_cleared_via_ui': True,
                            'credentials_entered': False, 'authenticated_account_tested': False})
        except Exception as error:
            failures.append({'family': family, 'phase': phase, 'error_type': type(error).__name__, 'timeout_seconds': getattr(error, 'timeout', None)})
        finally:
            subprocess.run(['xcrun', 'simctl', 'shutdown', identifier], check=False,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            (OUTPUT / 'signin-receipt.json').write_text(json.dumps({'passed': results, 'failed': failures}, indent=2) + '\n')
    if failures:
        raise SystemExit('One or more independent iPhone/iPad sign-in checks failed')


if __name__ == '__main__':
    main()
