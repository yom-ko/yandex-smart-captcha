import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest
import xml.etree.ElementTree as ET


SKILL = Path(__file__).resolve().parents[1]
SCRIPTS = SKILL / 'scripts'


class HelperTests(unittest.TestCase):
    def test_patch_current_example_preserves_external_navigation_and_adds_controls(self):
        source = SKILL.parents[2] / 'example' / 'lib' / 'main.dart'
        with tempfile.TemporaryDirectory() as directory:
            target = Path(directory) / 'main.dart'
            target.write_text(source.read_text())
            command = ['python3', '-B', str(SCRIPTS / 'patch_example.py')]
            result = subprocess.run(
                command + ['apply', str(target)], text=True, capture_output=True,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout.strip(), 'ok')
            patched = target.read_text()
            self.assertIn("debugPrint('called: onNavigationRequest: ${url.host}');", patched)
            self.assertLess(patched.index('if (e2eBlockNavigation) return false;'),
                            patched.index('unawaited(_openExternalLink(url));'))
            self.assertIn('return false;\n  }\n\n  Future<void> _openExternalLink', patched)
            self.assertIn("_controller.reload();\n                        debugPrint('called: reload done');", patched)
            self.assertIn('offstage: e2eOffstage', patched)
            self.assertNotIn("debugPrint('called: onNavigationRequest: $url');", patched)
            for name, value in (('invisible', 'true'), ('offstage', 'true'), ('block_nav', 'true')):
                subprocess.run(command + ['set', str(target), name, value], check=True,
                               text=True, capture_output=True)
            self.assertIn('const e2eOffstage = true;', target.read_text())

    def test_patch_failure_leaves_example_untouched(self):
        source = (SKILL.parents[2] / 'example' / 'lib' / 'main.dart').read_text()
        with tempfile.TemporaryDirectory() as directory:
            target = Path(directory) / 'main.dart'
            anchor = '  bool _onNavigationRequest(Uri url) {'
            self.assertIn(anchor, source)
            source = source.replace(anchor, '')
            target.write_text(source)
            result = subprocess.run(
                ['python3', '-B', str(SCRIPTS / 'patch_example.py'), 'apply', str(target)],
                text=True, capture_output=True,
            )
            self.assertEqual(result.returncode, 1)
            self.assertIn(f'expected one match, found 0: {anchor.strip()!r}', result.stderr)
            self.assertEqual(target.read_text(), source)

    def test_snapshot_excludes_ignored_env_and_untracked_sensitive_subtree(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            repo = root / 'repo'
            repo.mkdir()
            subprocess.run(['git', 'init', '-q', str(repo)], check=True)
            (repo / 'example').mkdir()
            (repo / 'private').mkdir()
            (repo / 'pubspec.yaml').write_text('name: fixture\n')
            (repo / '.gitignore').write_text('example/.env\n')
            (repo / 'deleted.txt').write_text('tracked\n')
            subprocess.run(
                ['git', '-C', str(repo), 'add', 'pubspec.yaml', '.gitignore', 'deleted.txt'],
                check=True,
            )
            (repo / 'deleted.txt').unlink()
            (repo / 'example' / '.env').write_text('SYNTHETIC=fixture\n')
            (repo / 'private' / 'secret.txt').write_text('untracked synthetic secret\n')
            (repo / 'private-other.txt').write_text('public\n')
            (repo / '[literal]\nname.txt').write_text('untracked\n')
            original_index = (repo / '.git' / 'index').read_bytes()
            run = root / 'run'
            run.mkdir()
            result = subprocess.run(
                ['bash', str(SCRIPTS / 'snapshot.sh'), str(run), './private/'],
                cwd=repo, text=True, capture_output=True, check=True,
            )
            self.assertIn('SNAPSHOT_OK', result.stdout)
            self.assertFalse((run / 'snapshot' / 'example' / '.env').exists())
            self.assertFalse((run / 'snapshot' / 'private').exists())
            self.assertFalse((run / 'snapshot' / 'deleted.txt').exists())
            self.assertEqual((run / 'snapshot' / 'private-other.txt').read_text(), 'public\n')
            self.assertEqual((run / 'snapshot' / '[literal]\nname.txt').read_text(), 'untracked\n')
            for content in ('SYNTHETIC=fixture\n', 'untracked synthetic secret\n'):
                secret_hash = subprocess.check_output(
                    ['git', 'hash-object', '--stdin'], input=content, text=True,
                ).strip()
                self.assertFalse((run / 'objects' / secret_hash[:2] / secret_hash[2:]).exists())
            self.assertEqual((repo / '.git' / 'index').read_bytes(), original_index)

    def test_snapshot_rejects_ambiguous_sensitive_paths_before_staging(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            repo = root / 'repo'
            repo.mkdir()
            subprocess.run(['git', 'init', '-q', str(repo)], check=True)
            (repo / 'pubspec.yaml').write_text('name: fixture\n')
            subprocess.run(['git', '-C', str(repo), 'add', 'pubspec.yaml'], check=True)
            for index, path in enumerate(('.', './', 'private//nested', 'private/./nested')):
                with self.subTest(path=path):
                    run = root / f'run-{index}'
                    run.mkdir()
                    result = subprocess.run(
                        ['bash', str(SCRIPTS / 'snapshot.sh'), str(run), path],
                        cwd=repo, text=True, capture_output=True,
                    )
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn('invalid sensitive path', result.stderr)
                    self.assertFalse((run / 'objects').exists())

    def test_snapshot_excludes_tracked_secrets_and_keeps_ignored_tracked_files(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            repo = root / 'repo'
            repo.mkdir()
            subprocess.run(['git', 'init', '-q', str(repo)], check=True)
            (repo / 'example').mkdir()
            (repo / 'private').mkdir()
            (repo / 'pubspec.yaml').write_text('name: fixture\n')
            (repo / '.gitignore').write_text('ignored.txt\n')
            (repo / 'ignored.txt').write_text('tracked\n')
            (repo / 'example' / '.env').write_text('SYNTHETIC=fixture\n')
            (repo / 'private' / 'secret.txt').write_text('synthetic\n')
            subprocess.run(
                ['git', '-C', str(repo), 'add', '-f', 'pubspec.yaml', '.gitignore',
                 'ignored.txt', 'example/.env', 'private/secret.txt'],
                check=True,
            )
            (repo / 'ignored.txt').write_text('working tree\n')
            original_index = (repo / '.git' / 'index').read_bytes()
            run = root / 'run'
            run.mkdir()
            result = subprocess.run(
                ['bash', str(SCRIPTS / 'snapshot.sh'), str(run), 'private'],
                cwd=repo, text=True, capture_output=True, check=True,
            )
            self.assertIn('SNAPSHOT_OK', result.stdout)
            self.assertEqual((run / 'snapshot' / 'ignored.txt').read_text(), 'working tree\n')
            self.assertFalse((run / 'snapshot' / 'example' / '.env').exists())
            self.assertFalse((run / 'snapshot' / 'private' / 'secret.txt').exists())
            secret_hash = subprocess.check_output(
                ['git', 'hash-object', '--stdin'], input='SYNTHETIC=fixture\n', text=True,
            ).strip()
            self.assertFalse((run / 'objects' / secret_hash[:2] / secret_hash[2:]).exists())
            self.assertEqual((repo / '.git' / 'index').read_bytes(), original_index)

    def test_events_rejects_missing_log(self):
        result = subprocess.run(
            ['bash', str(SCRIPTS / 'events.sh'), '/nonexistent/e2e-log', 'count', 'onCaptchaReady'],
            text=True, capture_output=True,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, '')

    def test_events_count_existing_log(self):
        with tempfile.TemporaryDirectory() as directory:
            log = Path(directory) / 'events.log'
            log.write_text('called: onCaptchaReady\ncalled: onCaptchaReady\n')
            result = subprocess.run(
                ['bash', str(SCRIPTS / 'events.sh'), str(log), 'count', 'onCaptchaReady'],
                text=True, capture_output=True, check=True,
            )
            self.assertEqual(result.stdout.strip(), '2')

    def test_events_allow_mode_and_reload_without_exposing_other_content(self):
        with tempfile.TemporaryDirectory() as directory:
            log = Path(directory) / 'events.log'
            log.write_text('Mode: invisible, offstage: true\ncalled: reload done\n'
                           'token=FAKE_SHORT_VALUE\n')
            result = subprocess.run(
                ['bash', str(SCRIPTS / 'events.sh'), str(log)],
                text=True, capture_output=True, check=True,
            )
            self.assertEqual(result.stdout, 'Mode: invisible, offstage: true\ncalled: reload done\n')

    def test_android_record_cleans_run_owned_path_on_pull_failure(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            adb = root / 'adb'
            adb.write_text(
                '#!/bin/sh\n'
                'echo "$*" >> "$MOCK_LOG"\n'
                'case "$*" in\n'
                '  *"shell mktemp"*) echo /data/local/tmp/e2e-rec.TEST123 ;;\n'
                '  *" pull "*) exit 7 ;;\n'
                'esac\n'
            )
            adb.chmod(0o755)
            env = dict(os.environ, E2E_TMP=directory, MOCK_LOG=str(root / 'calls'),
                       PATH=directory + os.pathsep + os.environ['PATH'])
            result = subprocess.run(
                ['bash', str(SCRIPTS / 'android.sh'), 'test-device', 'record', '1', str(root / 'record.mp4')],
                env=env, text=True, capture_output=True,
            )
            self.assertNotEqual(result.returncode, 0)
            calls = (root / 'calls').read_text()
            self.assertIn('shell rm -f /data/local/tmp/e2e-rec.TEST123', calls)
            self.assertNotIn('/sdcard/e2e-rec.mp4', calls)

    def test_patrol_uses_failure_body_without_printing_secrets(self):
        with tempfile.TemporaryDirectory() as directory:
            case = ET.Element('testcase', name='loads SmartCaptcha and enables the controls FAKE_SHORT_VALUE')
            failure = ET.SubElement(case, 'failure', message='java.lang.AssertionError: Dart test failed')
            failure.text = 'A SemanticsHandle was active at the end of the test. token=FAKE_SHORT_VALUE'
            suite = ET.Element('testsuite')
            suite.append(case)
            ET.ElementTree(suite).write(Path(directory) / 'result.xml')
            result = subprocess.run(
                ['python3', str(SCRIPTS / 'patrol_results.py'), 'android', directory],
                text=True, capture_output=True, check=True,
            )
            self.assertIn('SemanticsHandle active at end of test', result.stdout)
            self.assertNotIn('FAKE_SHORT_VALUE', result.stdout)

    def test_patrol_rejects_unknown_test_name_without_printing_it(self):
        with tempfile.TemporaryDirectory() as directory:
            suite = ET.Element('testsuite')
            ET.SubElement(suite, 'testcase', name='FAKE_SHORT_VALUE')
            ET.ElementTree(suite).write(Path(directory) / 'result.xml')
            result = subprocess.run(
                ['python3', str(SCRIPTS / 'patrol_results.py'), 'android', directory],
                text=True, capture_output=True,
            )
            self.assertNotEqual(result.returncode, 0)
            self.assertNotIn('FAKE_SHORT_VALUE', result.stdout)

    def run_fake_chrome(self, response, target='owned', command='nav',
                        ws_url='ws://127.0.0.1:9333/devtools/page/owned',
                        arguments=None, dom=None, calls=None, signal_on_navigation=False):
        source = """
          const fs = await import('node:fs');
          const record = (line) => {
            if (process.env.CALLS) fs.appendFileSync(process.env.CALLS, line + '\\n');
          };
          if (process.env.DOM) {
            const state = JSON.parse(process.env.DOM);
            const node = (label, disabled = false) => ({
              textContent: label,
              getAttribute: (key) => key === 'aria-disabled' ? String(disabled) : null,
              click: () => record('clicked ' + label),
            });
            globalThis.document = {
              visibilityState: 'visible',
              querySelector: () => null,
              querySelectorAll: (selector) => selector === '[role=button]'
                ? Object.entries(state.buttons).map(([label, status]) => node(label, status === 'disabled'))
                : [node(state.events)],
            };
          }
          class FakeSocket {
            constructor() { queueMicrotask(() => this.onopen()); }
            send(text) {
              const { id, method, params } = JSON.parse(text);
              record(method + ' ' + JSON.stringify(params));
              if (method === 'Page.navigate' && process.env.SIGNAL_NAV === '1') {
                queueMicrotask(() => process.emit('SIGTERM'));
              }
              if (process.env.RESPONSE === 'close') queueMicrotask(() => this.onclose());
              else {
                const result = process.env.DOM && method === 'Runtime.evaluate'
                  ? { result: { result: { value: (0, eval)(params.expression) } } }
                  : JSON.parse(process.env.RESPONSE);
                queueMicrotask(() => this.onmessage({ data: JSON.stringify({ id, ...result }) }));
              }
            }
            close() {}
          }
          globalThis.WebSocket = FakeSocket;
          globalThis.fetch = async () => ({ ok: true, json: async () => [
            { type: 'page', id: 'owned', webSocketDebuggerUrl: process.env.WS_URL }
          ] });
          process.argv = ['node', 'web.mjs', 'chrome', process.env.COMMAND,
            ...JSON.parse(process.env.ARGUMENTS)];
          await import(process.env.SCRIPT_URL);
        """
        env = dict(os.environ, E2E_CHROME_PORT='9333', E2E_CHROME_TARGET_ID=target, RESPONSE=response,
                   COMMAND=command, WS_URL=ws_url,
                   SIGNAL_NAV='1' if signal_on_navigation else '0',
                   ARGUMENTS=json.dumps(arguments if arguments is not None else
                                        ['1' if command == 'block' else 'http://unused.invalid']),
                   SCRIPT_URL=(SCRIPTS / 'web.mjs').as_uri())
        if dom is not None:
            env['DOM'] = json.dumps(dom)
        if calls is not None:
            env['CALLS'] = str(calls)
        return subprocess.run(
            ['node', '--input-type=module', '-e', source], env=env,
            text=True, capture_output=True, timeout=5,
        )

    def test_chrome_protocol_error_is_not_reported_as_navigation(self):
        result = self.run_fake_chrome('{"error":{"code":-32000,"message":"FAKE_SHORT_VALUE"}}')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn('navigated', result.stdout)
        self.assertNotIn('FAKE_SHORT_VALUE', result.stderr)

    def test_chrome_navigation_error_is_not_reported_as_success(self):
        result = self.run_fake_chrome('{"result":{"errorText":"failure"}}')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn('navigated', result.stdout)

    def test_chrome_refuses_a_different_page(self):
        result = self.run_fake_chrome('{"result":{}}', target='other')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn('navigated', result.stdout)

    def test_chrome_refuses_a_nonlocal_debugger(self):
        result = self.run_fake_chrome('{"result":{}}', ws_url='ws://remote.invalid:9333/page')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn('navigated', result.stdout)

    def test_chrome_disconnect_fails_without_waiting_for_timeout(self):
        result = self.run_fake_chrome('close')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn('navigated', result.stdout)

    def test_chrome_state_rejects_untrusted_event_text(self):
        response = '{"result":{"result":{"value":"{\\"events\\":\\"E2E: token=FAKE_SHORT_VALUE\\",\\"buttons\\":{}}"}}}'
        result = self.run_fake_chrome(response, command='state')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn('FAKE_SHORT_VALUE', result.stdout + result.stderr)

    def test_chrome_state_accepts_expected_events(self):
        response = '{"result":{"result":{"value":"{\\"events\\":\\"E2E: Wasm: false | called: onCaptchaReady\\",\\"buttons\\":{\\"Execute\\":\\"enabled\\"}}"}}}'
        result = self.run_fake_chrome(response, command='state')
        self.assertEqual(result.returncode, 0)
        self.assertIn('onCaptchaReady', result.stdout)

    def test_chrome_block_holds_the_connection(self):
        start = time.monotonic()
        result = self.run_fake_chrome('{"result":{}}', command='block')
        self.assertGreaterEqual(time.monotonic() - start, 0.9)
        self.assertEqual(result.returncode, 0)
        self.assertIn('blocking', result.stdout)
        self.assertIn('block ok', result.stdout)

    def test_chrome_block_navigates_after_blocking_and_explicitly_clears_rules(self):
        with tempfile.TemporaryDirectory() as directory:
            calls = Path(directory) / 'calls'
            result = self.run_fake_chrome('{"result":{}}', command='block',
                                          arguments=['1', 'http://127.0.0.1:8090/'], calls=calls)
            self.assertEqual(result.returncode, 0)
            methods = calls.read_text()
            self.assertLess(methods.index('Network.setBlockedURLs'), methods.index('Page.navigate'))
            self.assertIn('Network.setBlockedURLs {"urls":[]}', methods)
            self.assertIn('Network.disable', methods)
            self.assertIn('unblocked', result.stdout)

    def test_chrome_semantic_tap_bypasses_overlay_and_rejects_disabled_control(self):
        with tempfile.TemporaryDirectory() as directory:
            calls = Path(directory) / 'calls'
            for status in ('enabled', 'disabled'):
                with self.subTest(status=status):
                    calls.write_text('')
                    result = self.run_fake_chrome(
                        '{"result":{}}', command='tap', arguments=['Reload'], calls=calls,
                        dom={'events': 'E2E: Wasm: false', 'buttons': {'Reload': status}},
                    )
                    self.assertEqual(result.returncode, 0 if status == 'enabled' else 1)
                    self.assertEqual('clicked Reload' in calls.read_text(), status == 'enabled')
                    self.assertNotIn('Input.dispatchMouseEvent', calls.read_text())

    def test_chrome_block_clears_rules_on_navigation_failure_and_termination(self):
        for response, signal, expected in (
            ('{"result":{"errorText":"failure"}}', False, 1),
            ('{"result":{}}', True, 0),
        ):
            with self.subTest(signal=signal), tempfile.TemporaryDirectory() as directory:
                calls = Path(directory) / 'calls'
                result = self.run_fake_chrome(
                    response, command='block', arguments=['30', 'http://127.0.0.1:8090/'],
                    calls=calls, signal_on_navigation=signal,
                )
                self.assertEqual(result.returncode, expected)
                self.assertIn('Network.setBlockedURLs {"urls":[]}', calls.read_text())
                self.assertIn('Network.disable', calls.read_text())
                self.assertIn('unblocked', result.stdout)

    def test_chrome_pre_ready_requires_rendered_controls_and_no_ready_event(self):
        cases = [
            ('E2E: Wasm: false', {'Execute': 'disabled', 'Reset': 'disabled', 'Destroy': 'disabled'}, 0),
            ('E2E: Wasm: false', {}, 1),
            ('E2E: Wasm: false | called: onCaptchaReady',
             {'Execute': 'disabled', 'Reset': 'disabled', 'Destroy': 'disabled'}, 1),
        ]
        for events, buttons, expected in cases:
            with self.subTest(events=events, buttons=buttons):
                result = self.run_fake_chrome(
                    '{"result":{}}', command='wait', arguments=['pre-ready', '1', '0'],
                    dom={'events': events, 'buttons': buttons},
                )
                self.assertEqual(result.returncode, expected)


if __name__ == '__main__':
    unittest.main()
