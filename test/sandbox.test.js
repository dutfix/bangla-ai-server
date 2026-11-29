'use strict';

const test = require('node:test');
const assert = require('node:assert');
const { runCode } = require('../sandbox');

// Each try first undoes the Python-level block on the js module, so it tests
// the process barrier itself.
const escape = (js) => `import sys\nfor m in ('js','pyodide_js','pyodide.ffi','pyodide.http'):\n    sys.modules.pop(m, None)\nimport pyodide.code\nprint(pyodide.code.run_js(${JSON.stringify(js)}))`;

test('python runs and prints', async () => {
  const r = await runCode({ language: 'python', code: 'import math\nprint([math.factorial(i) for i in range(6)])' });
  assert.equal(r.ok, true, r.error);
  assert.match(r.stdout, /\[1, 1, 2, 6, 24, 120\]/);
});

test('javascript runs and prints', async () => {
  const r = await runCode({ language: 'javascript', code: 'console.log([1,2,3].map(x=>x*2).join(","))' });
  assert.equal(r.ok, true, r.error);
  assert.match(r.stdout, /2,4,6/);
});

test('python cannot start processes, write files, read the server environment or reach the network', async () => {
  const tries = [
    escape('globalThis.process.getBuiltinModule("child_process").execSync("id").toString()'),
    escape('globalThis.process.getBuiltinModule("fs").writeFileSync("/tmp/bangla-sandbox-x","1")'),
    escape('globalThis.process.getBuiltinModule("fs").readFileSync("/etc/hostname","utf8")'),
    escape('JSON.stringify(globalThis.process.env)'),
  ];
  const results = [];
  for (const code of tries) results.push(await runCode({ language: 'python', code }));
  assert.equal(results[0].ok, false, 'child_process ran');
  assert.equal(results[1].ok, false, 'file write worked');
  assert.equal(results[2].ok, false, 'read outside the app worked');
  // An empty environment: no secrets.
  assert.ok(!/DATABASE_URL|TOKEN|KEY/.test(results[3].stdout), results[3].stdout);
  const net = await runCode({ language: 'python', code: escape('typeof globalThis.fetch') });
  assert.match(net.stdout, /undefined/);
  const sock = await runCode({ language: 'python', code: escape('typeof globalThis.process.getBuiltinModule("net").connect') });
  assert.equal(sock.ok, false, 'net module reachable');
});

test('endless loops stop', { timeout: 40000 }, async () => {
  const r = await runCode({ language: 'javascript', code: 'while(true){}' });
  assert.equal(r.ok, false);
  assert.match(r.error, /Timed out/);
});
