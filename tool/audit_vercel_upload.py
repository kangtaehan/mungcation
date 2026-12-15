"""Check a Vercel CLI --dry --format=json manifest without uploading anything."""
import argparse
import json
from pathlib import Path


def expected_paths(root):
    root = Path(root)
    paths = {'vercel.json', 'pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml',
             'tool/build_vercel.py', 'tool/audit_web_bundle.py', 'api/places.mjs', 'api/vworld-tiles.mjs'}
    for folder in ('lib', 'web', 'assets'):
        paths.update(p.relative_to(root).as_posix()
                     for p in (root / folder).rglob('*') if p.is_file())
    return paths


def audit_manifest(manifest, root):
    expected = expected_paths(root)
    actual = {entry['path'].replace('\\', '/') for entry in manifest['files']}
    missing, unexpected = expected - actual, actual - expected
    return {'passed': not missing and not unexpected,
            'included_files': len(actual), 'expected_files': len(expected),
            'missing_files': len(missing), 'unexpected_files': len(unexpected)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('manifest')
    args = parser.parse_args()
    raw = Path(args.manifest).read_bytes()
    # Windows PowerShell 5 redirection writes UTF-16; modern shells use UTF-8.
    encoding = 'utf-16' if raw.startswith((b'\xff\xfe', b'\xfe\xff')) else 'utf-8-sig'
    manifest = json.loads(raw.decode(encoding))
    report = audit_manifest(manifest, Path(__file__).resolve().parents[1])
    print(json.dumps(report))
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
