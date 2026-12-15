import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from audit_web_bundle import audit_bundle
from build_vercel import build_environment, verify_flutter
from audit_vercel_upload import audit_manifest, expected_paths

ROOT = Path(__file__).resolve().parents[1]

class VercelReadinessTests(unittest.TestCase):
    def test_vworld_live_tiles_disable_browser_and_cdn_cache(self):
        config = json.loads((ROOT / 'vercel.json').read_text())
        route = next(r for r in config['routes'] if r.get('src') == '/api/vworld-tiles')
        for header in ('Cache-Control', 'CDN-Cache-Control', 'Vercel-CDN-Cache-Control'):
            self.assertEqual(route['headers'][header], 'no-store')

    def test_place_api_explicitly_disables_cache_before_filesystem_routing(self):
        routes = json.loads((ROOT / 'vercel.json').read_text())['routes']
        index = next(i for i, r in enumerate(routes) if r.get('src') == '/api/places')
        self.assertEqual(routes[index]['headers']['Cache-Control'], 'no-store')
        self.assertLess(index, next(i for i, r in enumerate(routes) if r.get('handle') == 'filesystem'))

    def test_upload_manifest_requires_sources_and_excludes_private_files(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            for folder in ('lib', 'web', 'assets'):
                (root / folder).mkdir()
                (root / folder / 'fixture').write_text('public fixture')
            entries = [{'path': path} for path in expected_paths(root)]
            self.assertTrue(audit_manifest({'files': entries}, root)['passed'])
            missing = [e for e in entries if e['path'] != 'tool/build_vercel.py']
            self.assertFalse(audit_manifest({'files': missing}, root)['passed'])
            private = entries + [{'path': 'config/app_keys.json'}]
            report = audit_manifest({'files': private}, root)
            self.assertFalse(report['passed'])
            self.assertEqual(report['unexpected_files'], 1)

    def bundle(self, root):
        (root / 'index.html').write_text('<base href="/">')
        (root / 'main.dart.js').write_text('safe fixture')
        (root / 'flutter_bootstrap.js').write_text('bootstrap fixture')

    def test_clean_bundle_and_private_config_rejection(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            self.bundle(root)
            self.assertTrue(audit_bundle(root, environment={})['passed'])
            (root / 'app_keys.json').write_text('{}')
            self.assertFalse(audit_bundle(root, environment={})['passed'])

    def test_environment_secret_and_encoded_value_are_detected_without_logging_values(self):
        import base64
        secret = 'test-only-credential-1234567890'
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            self.bundle(root)
            (root / 'main.dart.js').write_text(base64.b64encode(secret.encode()).decode())
            report = audit_bundle(root, environment={'EXAMPLE_SECRET': secret})
            self.assertFalse(report['passed'])
            self.assertNotIn(secret, json.dumps(report))

    def test_user_files_are_never_a_deployable_asset(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            self.bundle(root)
            (root / 'mungcation.json').write_text('{"pet":"private fixture"}')
            self.assertFalse(audit_bundle(root, environment={})['passed'])

    def test_build_does_not_inherit_defines_or_debug_echo(self):
        env = build_environment({'DART_DEFINES': 'fixture', 'VWORLD_API_KEY': 'fixture', 'KAKAO_REST_API_KEY': 'server-only', 'DEBUG': '1', 'PATH': 'keep'})
        self.assertNotIn('DART_DEFINES', env)
        self.assertNotIn('VWORLD_API_KEY', env)
        self.assertNotIn('KAKAO_REST_API_KEY', env)
        self.assertNotIn('DEBUG', env)
        self.assertEqual(env['PATH'], 'keep')

    def test_wrong_flutter_version_fails_before_build(self):
        with patch('build_vercel.subprocess.check_output', return_value='{"frameworkVersion":"0.0.0"}'):
            with self.assertRaises(RuntimeError):
                verify_flutter('flutter', {})

    def test_first_run_sdk_messages_do_not_break_version_detection(self):
        with patch('build_vercel.subprocess.check_output', return_value='Preparing SDK\n{"frameworkVersion":"3.41.9"}\n'):
            verify_flutter('flutter', {})

    def test_static_files_precede_spa_fallback_and_git_cannot_auto_publish(self):
        config = json.loads((ROOT / 'vercel.json').read_text())
        self.assertEqual(config['outputDirectory'], 'build/web')
        self.assertFalse(config['git']['deploymentEnabled'])
        filesystem = next(i for i, route in enumerate(config['routes']) if route.get('handle') == 'filesystem')
        fallback = next(i for i, route in enumerate(config['routes']) if route.get('dest') == '/index.html')
        self.assertLess(filesystem, fallback)
        self.assertTrue(any(route.get('status') == 404 for route in config['routes'][filesystem+1:fallback]))

if __name__ == '__main__':
    unittest.main()
