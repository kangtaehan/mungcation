"""Audit static output without printing credentials or reading user browser data."""
import argparse
import base64
import json
import os
import re
from pathlib import Path
from urllib.parse import quote, unquote


def secret_patterns(environment, keys_file=None):
    values = [(k, v) for k, v in environment.items()
              if re.search(r'(KEY|TOKEN|SECRET|PASSWORD)', k, re.I)]
    if keys_file and Path(keys_file).is_file():
        config = json.loads(Path(keys_file).read_text(encoding='utf-8-sig'))
        values += [(k, v) for k, v in config.items() if isinstance(v, str)]
    patterns = set()
    for key, value in values:
        if len(value.strip()) < 12:
            continue
        for variant in {value.strip(), unquote(value.strip()), unquote(unquote(value.strip()))}:
            patterns.update((variant.encode(), quote(variant, safe='').encode(),
                             base64.b64encode(variant.encode()),
                             base64.b64encode(f'{key}={variant}'.encode())))
    return patterns


def audit_bundle(directory, *, environment=None, keys_file=None):
    root = Path(directory).resolve()
    patterns = secret_patterns(os.environ if environment is None else environment, keys_file)
    files = [p for p in root.rglob('*') if p.is_file()]
    private = matches = 0
    for path in files:
        relative = path.relative_to(root)
        if (path.is_symlink() or path.name.lower() in {
            'app_keys.json', 'key.properties', 'local.properties', 'mungcation.json',
            'service-account.json', 'serviceaccount.json',
        } or path.name.startswith('.env') or path.suffix.lower() in {
            '.gpx', '.xlsx', '.p12', '.pem', '.jks', '.keystore',
        } or 'pet_media' in relative.parts):
            private += 1
        body = path.read_bytes()
        if (any(pattern in body for pattern in patterns) or
                re.search(rb'-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----', body) or
                re.search(rb'AKIA[0-9A-Z]{16}', body)):
            matches += 1
    entrypoints = all((root / name).is_file() for name in
                      ('index.html', 'main.dart.js', 'flutter_bootstrap.js'))
    return {'passed': entrypoints and private == 0 and matches == 0,
            'files_checked': len(files), 'entrypoints_present': entrypoints,
            'private_files': private, 'credential_matches': matches}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', nargs='?', default='build/web')
    parser.add_argument('--keys-file', default='config/app_keys.json')
    args = parser.parse_args()
    report = audit_bundle(args.directory, keys_file=args.keys_file)
    print(json.dumps(report))
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
