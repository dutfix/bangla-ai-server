'use strict';

// Runs one piece of user code and prints one JSON line: {ok, stdout, error}.
// Started by sandbox.js in its own process with an empty environment, a
// memory cap, Node's permission model (no file writes, no child processes,
// no workers) and a hard timeout. Python runs in Pyodide (WebAssembly) and
// JavaScript in QuickJS (WebAssembly): neither can reach the network or the
// server's files.

const MAX_OUT = 20000;

async function readInput() {
  let data = '';
  for await (const chunk of process.stdin) data += chunk;
  return JSON.parse(data);
}

function finish(out) {
  process.stdout.write(`${JSON.stringify(out)}\n`, () => process.exit(0));
}

async function runPython(code) {
  // Pyodide reads file-flag constants through process.binding, which the
  // permission model turns off; hand it the same constants instead.
  const fsConst = require('node:fs').constants;
  const osConst = require('node:os').constants;
  process.binding = (name) => {
    if (name === 'constants') return { fs: fsConst, os: osConst };
    throw new Error('Not available in the sandbox.');
  };
  const { loadPyodide } = require('pyodide');
  const py = await loadPyodide({ stdout: () => {}, stderr: () => {} });
  // No network from Python, and no way back into Node's network modules.
  delete globalThis.fetch;
  delete globalThis.WebSocket;
  delete globalThis.EventSource;
  const getBuiltin = process.getBuiltinModule && process.getBuiltinModule.bind(process);
  if (getBuiltin) {
    const allowed = new Set(['fs', 'os', 'path', 'url', 'util', 'crypto', 'buffer', 'events', 'stream', 'string_decoder', 'perf_hooks']);
    process.getBuiltinModule = (id) => {
      const name = String(id).replace(/^node:/, '');
      if (!allowed.has(name)) throw new Error('Not available in the sandbox.');
      return getBuiltin(id);
    };
  }
  let out = '';
  const add = (s) => {
    if (out.length < MAX_OUT) out += `${s}\n`;
  };
  py.setStdout({ batched: add });
  py.setStderr({ batched: add });
  await py.runPythonAsync('import sys\nfor _m in ("js", "pyodide_js", "pyodide.ffi", "pyodide.http"):\n    sys.modules[_m] = None\ndel _m');
  try {
    const r = await py.runPythonAsync(code);
    if (r !== undefined && r !== null && !out.trim()) add(String(r));
    return { ok: true, stdout: out.slice(0, MAX_OUT) };
  } catch (e) {
    const msg = String((e && e.message) || e);
    // Keep the useful end of the traceback.
    const lines = msg.split('\n').filter((l) => !/_pyodide|pyodide\/|File "<exec>", line \d+, in <module>$/.test(l));
    return { ok: false, stdout: out.slice(0, MAX_OUT), error: lines.slice(-8).join('\n').slice(0, 2000) };
  }
}

async function runJs(code) {
  const { getQuickJS } = require('quickjs-emscripten');
  const q = await getQuickJS();
  const rt = q.newRuntime();
  rt.setMemoryLimit(64 * 1024 * 1024);
  rt.setMaxStackSize(1024 * 1024);
  const deadline = Date.now() + 8000;
  rt.setInterruptHandler(() => Date.now() > deadline);
  const vm = rt.newContext();
  let out = '';
  const log = vm.newFunction('log', (...args) => {
    const parts = args.map((h) => {
      const v = vm.dump(h);
      return typeof v === 'string' ? v : JSON.stringify(v);
    });
    if (out.length < MAX_OUT) out += `${parts.join(' ')}\n`;
  });
  const con = vm.newObject();
  for (const k of ['log', 'info', 'warn', 'error']) vm.setProp(con, k, log);
  vm.setProp(vm.global, 'console', con);
  con.dispose();
  log.dispose();
  const r = vm.evalCode(code, 'main.js');
  let res;
  if (r.error) {
    const e = vm.dump(r.error);
    r.error.dispose();
    const msg = e && typeof e === 'object' ? `${e.name || 'Error'}: ${e.message || ''}` : String(e);
    res = { ok: false, stdout: out, error: Date.now() > deadline ? 'Timed out after 8 seconds.' : msg };
  } else {
    const v = vm.dump(r.value);
    r.value.dispose();
    if (v !== undefined && !out.trim()) out += `${typeof v === 'string' ? v : JSON.stringify(v)}\n`;
    res = { ok: true, stdout: out };
  }
  vm.dispose();
  rt.dispose();
  return res;
}

(async () => {
  try {
    const { language, code } = await readInput();
    finish(language === 'python' ? await runPython(code) : await runJs(code));
  } catch (e) {
    finish({ ok: false, stdout: '', error: String((e && e.message) || e).slice(0, 1000) });
  }
})();
