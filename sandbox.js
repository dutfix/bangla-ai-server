'use strict';

// Safe code running for the agents (Shongket above all): Python and
// JavaScript, each run in a fresh child process (see sandbox_child.js).
// One run at a time; 20 seconds and 256 MB at most; no network, no files,
// no environment variables.

const { spawn } = require('node:child_process');
const path = require('node:path');

const TIMEOUT_MS = 20000;
const MAX_CODE = 20000;
let busy = Promise.resolve();

function permissionFlags() {
  const [major, minor] = process.versions.node.split('.').map(Number);
  const flag = major > 23 || (major === 23 && minor >= 5) || (major === 22 && minor >= 13) ? '--permission' : major >= 20 ? '--experimental-permission' : '';
  if (!flag) return [];
  const root = __dirname;
  return [flag, `--allow-fs-read=${root}${path.sep}*`, `--allow-fs-read=${path.join(root, 'node_modules')}${path.sep}*`];
}

function runOnce(language, code) {
  return new Promise((resolve) => {
    const child = spawn(process.execPath, ['--max-old-space-size=256', ...permissionFlags(), path.join(__dirname, 'sandbox_child.js')], {
      env: {},
      cwd: __dirname,
      stdio: ['pipe', 'pipe', 'pipe'],
    });
    let out = '';
    let err = '';
    const timer = setTimeout(() => {
      child.kill('SIGKILL');
      resolve({ ok: false, stdout: '', error: `Timed out after ${TIMEOUT_MS / 1000} seconds.` });
    }, TIMEOUT_MS);
    child.stdout.on('data', (d) => {
      if (out.length < 200000) out += d;
    });
    child.stderr.on('data', (d) => {
      if (err.length < 4000) err += d;
    });
    child.on('close', () => {
      clearTimeout(timer);
      const line = out.trim().split('\n').pop();
      try {
        resolve(JSON.parse(line));
      } catch {
        resolve({ ok: false, stdout: '', error: (err.trim().split('\n').slice(-3).join('\n') || 'The code runner stopped.').slice(0, 800) });
      }
    });
    child.stdin.end(JSON.stringify({ language, code }));
  });
}

/** run_code tool: { language: 'python'|'javascript', code } */
async function runCode(args) {
  const language = /^py/i.test(String(args.language || 'python')) ? 'python' : 'javascript';
  const code = typeof args.code === 'string' ? args.code.slice(0, MAX_CODE) : '';
  if (!code.trim()) throw new Error('There is no code to run.');
  const started = Date.now();
  const job = busy.then(() => runOnce(language, code));
  busy = job.catch(() => {});
  const r = await job;
  return { language, ...r, ms: Date.now() - started, note: 'Ran in a sandbox: no internet, no files, 20 seconds at most.' };
}

module.exports = { runCode };
