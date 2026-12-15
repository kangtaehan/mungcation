"""Build static web output only. This tool never logs in, links or deploys."""
import hashlib
import json
import os
import platform
import shutil
import subprocess
import tarfile
from pathlib import Path
from urllib.request import urlopen

from audit_web_bundle import audit_bundle

VERSION = '3.41.9'
ARCHIVE_URL = f'https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_{VERSION}-stable.tar.xz'
ARCHIVE_SHA256 = 'cf2631dde02570733921a530f47a96abe896b5e334682d2743c29530ea88bb2e'


def build_environment(source):
    env = {k: v for k, v in source.items() if not (
        k.upper().startswith('DART_DEFINE') or k.upper() in {'DEBUG', 'VWORLD_API_KEY', 'KAKAO_REST_API_KEY'})}
    env.update(CI='true', FLUTTER_SUPPRESS_ANALYTICS='true')
    return env


def verify_flutter(executable, environment):
    output = subprocess.check_output(
        [executable, '--version', '--machine'], env=environment, text=True)
    # A freshly extracted SDK can print bootstrap progress before machine JSON.
    start = output.find('{')
    if start < 0:
        raise RuntimeError('Flutter did not report a machine-readable version.')
    version = json.loads(output[start:])
    if version.get('frameworkVersion') != VERSION:
        raise RuntimeError(f'Install Flutter {VERSION}; refusing a different SDK.')


def install_flutter(cache):
    if platform.system() != 'Linux' or platform.machine() not in {'x86_64', 'AMD64'}:
        raise RuntimeError(f'Install Flutter {VERSION} on this platform first.')
    cache.mkdir(parents=True, exist_ok=True)
    sdk = cache / f'flutter-{VERSION}'
    executable = sdk / 'flutter/bin/flutter'
    if executable.is_file():
        return str(executable)
    archive = cache / f'flutter-{VERSION}.tar.xz'
    print(f'Downloading the official Flutter {VERSION} SDK.', flush=True)
    digest = hashlib.sha256()
    with urlopen(ARCHIVE_URL, timeout=120) as response, archive.open('wb') as target:
        while chunk := response.read(1024 * 1024):
            digest.update(chunk)
            target.write(chunk)
    if digest.hexdigest() != ARCHIVE_SHA256:
        raise RuntimeError('Flutter SDK checksum mismatch; refusing extraction.')
    sdk.mkdir(parents=True, exist_ok=True)
    with tarfile.open(archive, 'r:xz') as source:
        source.extractall(sdk, filter='data')
    archive.unlink()
    return str(executable)


def main():
    root = Path.cwd()
    original_env = dict(os.environ)
    environment = build_environment(original_env)
    flutter = shutil.which('flutter') or install_flutter(root / '.vercel/cache')
    verify_flutter(flutter, environment)
    commands = [
        ['pub', 'get'],
        ['analyze'],
        ['build', 'web', '--release', '--base-href=/', '--no-web-resources-cdn'],
    ]
    for arguments in commands:
        subprocess.run([flutter, *arguments], env=environment,
                       stderr=subprocess.STDOUT, check=True)
    report = audit_bundle(root / 'build/web', environment=original_env,
                          keys_file=root / 'config/app_keys.json')
    print(json.dumps(report), flush=True)
    if not report['passed']:
        raise RuntimeError('Static bundle failed the credential/privacy audit.')


if __name__ == '__main__':
    main()
