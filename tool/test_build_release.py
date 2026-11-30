import json
from pathlib import Path
import tempfile
import subprocess
import sys
import os
import unittest
from build_release import release_key, build_command, execute_build
from unittest import mock


class ReleaseMapTest(unittest.TestCase):
    def test_native_warnings_are_logged_without_becoming_parent_stderr_errors(self):
        for status in [0, 7]:
            with self.subTest(status=status):
                child = 'import sys, os; print(os.environ.get("DEBUG", "unset")); print("SDK warning", file=sys.stderr); sys.exit(' + str(status) + ')'
                runner = (
                    'import sys; from pathlib import Path; '
                    f'sys.path.insert(0, {str(Path(__file__).resolve().parent)!r}); '
                    'import build_release as b; '
                    f'b.build_command = lambda *args: [sys.executable, "-c", {child!r}]; '
                    'sys.exit(b.execute_build("apk", "test-key-123456789", Path.cwd(), sys.executable))'
                )
                environment = dict(os.environ, DEBUG='1')
                result = subprocess.run([sys.executable, '-c', runner], capture_output=True, text=True, env=environment)
                self.assertEqual(result.returncode, status)
                self.assertEqual(result.stderr, '')
                self.assertIn('SDK warning', result.stdout)
                self.assertIn('unset', result.stdout)

    def test_ascii_mobile_build_receives_only_the_map_define_and_preserves_exit_status(self):
        for status in [0, 7]:
            with self.subTest(status=status), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                define_paths = []
                def run(command, *, cwd, check, stderr=None, env=None):
                    self.assertEqual(cwd, root)
                    self.assertEqual(stderr, subprocess.STDOUT)
                    self.assertNotIn('DEBUG', env)
                    self.assertEqual(command[:3], ['flutter-test', 'build', 'apk'])
                    defines = Path(next(item.split('=', 1)[1] for item in command if item.startswith('--dart-define-from-file=')))
                    self.assertEqual(json.loads(defines.read_text()), {'VWORLD_API_KEY': 'test-key-123456789'})
                    define_paths.append(defines)
                    return mock.Mock(returncode=status)
                with mock.patch('build_release.subprocess.run', side_effect=run):
                    result = execute_build('apk', 'test-key-123456789', root, 'flutter-test')
                self.assertEqual(result, status)
                self.assertTrue(all(not path.exists() for path in define_paths))
    def test_key_comes_from_ci_or_private_local_file(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / 'app_keys.json'
            path.write_text(json.dumps({'VWORLD_API_KEY': 'local-test-key-12345'}))
            self.assertEqual(release_key({}, path), 'local-test-key-12345')
            self.assertEqual(release_key({'VWORLD_API_KEY': 'ci-test-key-12345'}, path), 'ci-test-key-12345')

    def test_a_release_never_silently_builds_without_a_map_key(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / 'missing.json'
            for env in [{}, {'VWORLD_API_KEY': 'bad/key'}, {'VWORLD_API_KEY': 'YOUR_VWORLD_APP_KEY'}]:
                with self.assertRaises(ValueError):
                    release_key(env, path)

    def test_all_platform_builds_receive_the_same_define_file(self):
        for target, output in [('android', 'appbundle'), ('ios', 'ipa'), ('web', 'web'), ('apk', 'apk'), ('ios-simulator', 'ios')]:
            command = build_command(target, 'private.json')
            self.assertEqual(command[:3], ['flutter', 'build', output])
            self.assertIn('--dart-define-from-file=private.json', command)
        self.assertIn('--release', build_command('android', 'private.json'))
        self.assertIn('--base-href=/mungcation/', build_command('web', 'private.json'))


if __name__ == '__main__':
    unittest.main()
