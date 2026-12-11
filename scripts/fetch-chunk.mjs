// scripts/fetch-chunk.mjs -- chunked HTTPS downloader for hosts that tarpit plain GETs.
//
// Why this exists on top of fetch.mjs: megadot.megacrit.com and GitHub release
// assets stall forever when asked for a whole file in one response (the request
// opens, headers arrive, then no body bytes ever come). The same hosts answer
// Range requests normally and very fast, and a few parallel connections multiply
// the throughput because the throttle is per connection:
//
//   plain GET                      -> idle timeout, 0 bytes (observed)
//   Range + browser User-Agent     -> ~600 KB/s single, 551 MB in 24 s at 4 conns
//
// So: HEAD for the size, split it into fixed chunks, fetch N chunks in parallel,
// write each at its offset, and keep a .part plus a .part.state resume file so a
// rerun only fetches what is still missing.
//
// Usage: node fetch-chunk.mjs <url> <outfile> [--connections=N] [--chunk-mb=N]
// Exit codes: 0 ok, 1 error, 2 bad args.

import { open, stat, rename, readFile, writeFile } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import https from 'node:https';
import http from 'node:http';

const argv = process.argv.slice(2);
const positional = argv.filter((a) => !a.startsWith('--'));
const opt = (name, dflt) => {
  const hit = argv.find((a) => a.startsWith(`--${name}=`));
  return hit ? Number(hit.split('=')[1]) : dflt;
};

const url = positional[0];
const out = positional[1];
const connections = Math.max(1, opt('connections', 4));
const chunkMb = Math.max(1, opt('chunk-mb', 8));

if (!url || !out) {
  console.error('usage: node fetch-chunk.mjs <url> <outfile> [--connections=4] [--chunk-mb=8]');
  process.exit(2);
}

const part = `${out}.part`;
const statePath = `${out}.part.state`;
const UA =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

function request(target, headers, method = 'GET') {
  return new Promise((resolve, reject) => {
    const follow = (u, hops) => {
      const lib = u.startsWith('https:') ? https : http;
      const req = lib.request(u, { method, headers }, (res) => {
        if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location && hops < 8) {
          res.resume();
          return follow(new URL(res.headers.location, u).toString(), hops + 1);
        }
        resolve(res);
      });
      req.setTimeout(90_000, () => req.destroy(new Error('idle timeout')));
      req.on('error', reject);
      req.end();
    };
    follow(target, 0);
  });
}

async function head() {
  const res = await request(url, { 'user-agent': UA, accept: '*/*' }, 'HEAD');
  res.resume();
  const len = Number(res.headers['content-length']);
  if (!len) throw new Error('no content-length');
  return len;
}

async function fetchChunk(fh, index, start, end) {
  const want = end - start + 1;
  for (let attempt = 1; ; attempt++) {
    try {
      const res = await request(url, {
        'user-agent': UA,
        accept: '*/*',
        'accept-encoding': 'identity',
        range: `bytes=${start}-${end}`,
      });
      if (res.statusCode !== 206) {
        res.resume();
        throw new Error(`status ${res.statusCode}`);
      }
      let pos = start;
      for await (const buf of res) {
        await fh.write(buf, 0, buf.length, pos);
        pos += buf.length;
      }
      if (pos - start !== want) throw new Error(`short chunk ${pos - start}/${want}`);
      return;
    } catch (e) {
      if (attempt > 6) throw new Error(`chunk ${index} failed: ${e.message}`);
      await new Promise((r) => setTimeout(r, 1000 * attempt));
    }
  }
}

async function main() {
  const total = await head();
  const chunkSize = chunkMb * 1024 * 1024;
  const count = Math.ceil(total / chunkSize);

  let done = new Array(count).fill(false);
  if (existsSync(statePath) && existsSync(part) && (await stat(part)).size === total) {
    try {
      const saved = JSON.parse(await readFile(statePath, 'utf8'));
      if (Array.isArray(saved) && saved.length === count) done = saved;
    } catch {
      done = new Array(count).fill(false);
    }
  }

  const fh = await open(part, 'r+').catch(async () => open(part, 'w+'));
  if ((await stat(part)).size !== total) await fh.truncate(total);

  let next = 0;
  let completed = done.filter(Boolean).length;
  const t0 = Date.now();
  console.log(`total=${(total / 1048576).toFixed(1)} MB chunks=${count} connections=${connections}`);

  const timer = setInterval(() => {
    const mb = Math.round((completed * chunkSize) / 1048576);
    console.log(`progress ${((completed / count) * 100).toFixed(1)}% ~${mb} MB (${((Date.now() - t0) / 1000).toFixed(0)}s)`);
  }, 10_000);

  async function worker() {
    for (;;) {
      const i = next++;
      if (i >= count) return;
      if (done[i]) continue;
      const start = i * chunkSize;
      const end = Math.min(total - 1, start + chunkSize - 1);
      await fetchChunk(fh, i, start, end);
      done[i] = true;
      completed++;
      await writeFile(statePath, JSON.stringify(done));
    }
  }

  try {
    await Promise.all(Array.from({ length: connections }, worker));
  } finally {
    clearInterval(timer);
    await fh.close();
  }
  await rename(part, out);
  console.log(`done ${out} ${(total / 1048576).toFixed(1)} MB in ${((Date.now() - t0) / 1000).toFixed(0)}s`);
}

main().catch((e) => {
  console.error(`ERR ${e.message}`);
  process.exit(1);
});
