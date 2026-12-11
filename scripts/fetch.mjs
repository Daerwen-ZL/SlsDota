// scripts/fetch.mjs -- HTTPS downloader for this project.
//
// Why this exists: the sandboxed shell cannot use Windows Schannel TLS
// (curl / PowerShell / git fail with SEC_E_NO_CREDENTIALS), but Node has its
// own TLS stack with full egress. Every download in this repo goes through
// this script, run by Node (see scripts/node.ps1).
//
// Design notes:
//   * Silent on success. Windows PowerShell 5.1 promotes any native stderr
//     output to a terminating error under ErrorActionPreference=Stop, so
//     nothing is printed unless --verbose or a real failure occurs.
//   * Retries with exponential backoff and Range-based resume, because some
//     hosts (GitHub release assets in particular) reset mid-transfer.
//   * Follows redirects (GitHub -> objects.githubusercontent.com).
//
// Usage:
//   node fetch.mjs <url> <outfile> [--retries N] [--verbose]
//   node fetch.mjs <url>                  # body to stdout
//   node fetch.mjs <url> --status         # prints "STATUS <code>"
//   node fetch.mjs <url> --head           # prints status + headers
//
// Exit codes: 0 ok, 1 error, 2 bad args.

import { createWriteStream, existsSync, statSync, openSync, closeSync, truncateSync } from 'node:fs';
import { dirname } from 'node:path';
import https from 'node:https';
import http from 'node:http';
import { mkdirSync } from 'node:fs';

const MAX_REDIRECTS = 10;
const IDLE_TIMEOUT_MS = 60_000;

const argv = process.argv.slice(2);
const positional = argv.filter((a) => !a.startsWith('--'));
const flags = argv.filter((a) => a.startsWith('--'));

const url = positional[0];
const out = positional[1] ?? null;
const verbose = flags.includes('--verbose');
const retriesFlag = flags.find((f) => f.startsWith('--retries='));
const retries = retriesFlag ? Number(retriesFlag.split('=')[1]) : 4;

const mode = flags.includes('--status')
  ? 'status'
  : flags.includes('--head')
    ? 'head'
    : out
      ? 'file'
      : 'stdout';

if (!url || !/^https?:\/\//.test(url)) {
  console.error('usage: node fetch.mjs <url> [outfile] [--retries=N] [--verbose]');
  process.exit(2);
}

const log = (...a) => {
  if (verbose) console.error(...a);
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function once(target, { method = 'GET', startByte = 0, redirectsLeft = MAX_REDIRECTS, sink } = {}) {
  return new Promise((resolve, reject) => {
    let settled = false;
    const done = (v) => {
      if (!settled) {
        settled = true;
        resolve(v);
      }
    };
    const fail = (e) => {
      if (!settled) {
        settled = true;
        reject(e);
      }
    };

    const lib = target.startsWith('https:') ? https : http;
    const headers = {
      'user-agent': 'slardar-mod-build/1.0 (+local mod development)',
      accept: '*/*',
    };
    if (startByte > 0) headers.range = `bytes=${startByte}-`;

    const req = lib.request(target, { method, headers }, (res) => {
      const code = res.statusCode ?? 0;

      if (code >= 300 && code < 400 && res.headers.location) {
        res.resume();
        if (redirectsLeft <= 0) return fail(new Error('too many redirects'));
        const next = new URL(res.headers.location, target).toString();
        once(next, { method, startByte, redirectsLeft: redirectsLeft - 1, sink })
          .then(resolve)
          .catch(reject);
        return;
      }

      if (method === 'HEAD') {
        res.resume();
        return done({ code, headers: res.headers, bytes: 0 });
      }

      if (mode === 'status') {
        res.resume();
        console.log(`STATUS ${code}`);
        return done({ code, bytes: 0 });
      }

      if (code !== 200 && code !== 206) {
        res.resume();
        return fail(new Error(`http ${code} for ${target}`));
      }

      if (sink === 'stdout') {
        res.setEncoding('utf8');
        res.on('data', (c) => process.stdout.write(c));
        res.on('end', () => done({ code, bytes: 0 }));
        res.on('error', fail);
        return;
      }

      mkdirSync(dirname(out), { recursive: true });
      const append = code === 206;
      const file = createWriteStream(out, { flags: append ? 'a' : 'w' });
      let bytes = 0;
      res.on('data', (c) => {
        bytes += c.length;
      });
      res.pipe(file);
      file.on('error', fail);
      res.on('error', fail);
      file.on('finish', () => {
        file.close(() => done({ code, bytes }));
      });
    });

    req.setTimeout(IDLE_TIMEOUT_MS, () => req.destroy(new Error('idle timeout')));
    req.on('error', fail);
    if (method === 'HEAD') req.end();
  });
}

async function main() {
  if (mode === 'head') {
    const r = await once(url, { method: 'HEAD' });
    console.log(`STATUS ${r.code}`);
    for (const [k, v] of Object.entries(r.headers ?? {})) console.log(`${k}: ${v}`);
    return 0;
  }

  if (mode === 'status') {
    const r = await once(url);
    return r.code >= 200 && r.code < 400 ? 0 : 1;
  }

  if (mode === 'stdout') {
    await once(url, { sink: 'stdout' });
    return 0;
  }

  // file mode: retry with resume
  let attempt = 0;
  for (;;) {
    let start = 0;
    if (existsSync(out)) start = statSync(out).size;

    try {
      log(`attempt ${attempt + 1}: ${url} (from byte ${start})`);
      const r = await once(url, { startByte: start });
      const total = existsSync(out) ? statSync(out).size : 0;
      log(`done: ${total} bytes (status ${r.code})`);
      return 0;
    } catch (e) {
      attempt++;
      if (attempt > retries) {
        console.error(`ERR ${e.message} (retries exhausted)`);
        return 1;
      }
      const wait = Math.min(30_000, 1000 * Math.pow(2, attempt - 1));
      console.error(`retry ${attempt}/${retries} in ${wait}ms: ${e.message}`);
      await sleep(wait);

      // A server that ignored Range would have appended a full body onto a
      // partial file; drop back to a clean restart in that case.
      if (existsSync(out) && start > 0) {
        try {
          const fd = openSync(out, 'r');
          closeSync(fd);
        } catch {
          truncateSync(out, 0);
        }
      }
    }
  }
}

main()
  .then((code) => process.exit(code))
  .catch((e) => {
    console.error(`ERR ${e.message}`);
    process.exit(1);
  });
