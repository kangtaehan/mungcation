const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const code = () => fs.readFileSync(path.join(__dirname, '../web/mungcation_loader.js'), 'utf8');

async function start(blockStorage = false) {
  const events = {}, removed = [], deleted = [], scripts = [];
  let complete;
  const ready = new Promise(resolve => complete = resolve);
  const status = { textContent: '' };
  const context = {
    URL, window: { addEventListener: (name, callback) => events[name] = callback },
    navigator: { serviceWorker: { getRegistrations: async () => {
      if (blockStorage) throw new Error('storage unavailable');
      return ['flutter_service_worker.js', 'other/worker.js'].map(file => ({
        active: { scriptURL: 'https://example.test/' + file },
        unregister: async () => removed.push(file),
      }));
    } } },
    caches: { keys: async () => ['flutter-app-cache', 'other-cache'],
      open: async () => ({ keys: async () => [
        { url: 'https://example.test/main.dart.js' },
        { url: 'https://example.test/other/user-data.json' },
      ], delete: async request => deleted.push(request.url) }),
      delete: () => { throw new Error('Must never delete an entire origin cache'); } },
    document: { baseURI: 'https://example.test/',
      getElementById: id => id === 'mungcation-status' ? status : { remove() {} },
      createElement: () => ({}), body: { appendChild: script => { scripts.push(script); complete(); } } },
  };
  vm.runInNewContext(code(), context);
  await ready;
  return { events, removed, deleted, scripts, status };
}

test('startup cleans only project static resources and preserves other applications', async () => {
  const result = await start();
  assert.deepEqual(result.removed, ['flutter_service_worker.js']);
  assert.deepEqual(result.deleted, ['https://example.test/main.dart.js']);
  assert.match(result.scripts[0].src, /flutter_bootstrap\.js/);
  result.events.error({ message: 'private-fixture' });
  assert.ok(!result.status.textContent.includes('private-fixture'));
});

test('denied browser storage never prevents bootstrap loading', async () => {
  assert.equal((await start(true)).scripts.length, 1);
});
