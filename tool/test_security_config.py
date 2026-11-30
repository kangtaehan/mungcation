"""Security contracts for CI and the existing static preview; no secrets needed."""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class SecurityConfigTests(unittest.TestCase):
    def test_workflows_do_not_keep_checkout_credentials_or_job_wide_secrets(self):
        for path in (ROOT / '.github/workflows').glob('*.yml'):
            source = path.read_text(encoding='utf-8')
            with self.subTest(workflow=path.name):
                self.assertNotRegex(source, r'(?m)^    env:\s*\n(?:      .*\n)*?      \w+:.*secrets\.')
                for checkout in re.finditer(r'(?m)^      - (?:name:[^\n]*\n        )?uses: actions/checkout@[^\n]+', source):
                    following = source[checkout.end():].split('\n      - ', 1)[0]
                    self.assertIn('persist-credentials: false', following)

    def test_ios_prs_build_without_secrets_and_trusted_key_is_step_scoped(self):
        source = (ROOT / '.github/workflows/validate-ios.yml').read_text()
        self.assertIn("github.event_name != 'pull_request' && github.ref == 'refs/heads/main'", source)
        self.assertRegex(source, r'(?m)^        env:\s*\n          VWORLD_API_KEY:')
        self.assertNotRegex(source, r'--check\b')
        script = (ROOT / 'tool/verify_ios.sh').read_text()
        self.assertIn('if [[ -n "${VWORLD_API_KEY:-}" ]]', script)
        self.assertIn('flutter build ios --simulator --debug --no-codesign', script)

    def test_static_policy_blocks_injected_scripts_without_disabling_flutter_wasm(self):
        headers = json.loads((ROOT / 'vercel.json').read_text())['routes'][0]['headers']
        policy = dict((part.strip().split(' ', 1) + [''])[:2] for part in headers['Content-Security-Policy'].split(';') if part.strip())
        self.assertEqual(policy.get('default-src'), "'self'")
        self.assertEqual(policy.get('script-src'), "'self' 'wasm-unsafe-eval'")
        self.assertEqual(policy.get('frame-src'), "'none'")
        self.assertEqual(policy.get('object-src'), "'none'")
        self.assertNotIn("'unsafe-eval'", policy['script-src'])
        self.assertNotIn("'unsafe-inline'", policy['script-src'])

    def test_actions_are_pinned_to_reviewable_commits(self):
        for path in (ROOT / '.github/workflows').glob('*.yml'):
            for action in re.findall(r'uses:\s*([^\s]+)', path.read_text()):
                self.assertRegex(action, r'^[\w-]+/[\w-]+@[a-f0-9]{40}$', path.name)

    def test_android_ci_uses_jdk_compatible_with_the_pinned_map_sdk(self):
        for name in ['ci.yml', 'build-android.yml']:
            source = (ROOT / '.github/workflows' / name).read_text()
            self.assertRegex(source, r"java-version:\s*['\"]?21['\"]?", name)


if __name__ == '__main__':
    unittest.main()
