// scripts/fetch.mjs — HTTPS downloader for this project.
//
// Why this exists: the sandboxed shell cannot use Windows Schannel
// (curl/PowerShell/git fail with SEC_E_NO_CREDENTIALS), but Electron's
// BoringSSL TLS stack works. We therefore run this script through
// Electron-as-Node (ELECTRON_RUN_AS_NODE=1), which needs no extra install
// and no elevation.
//
// Usage:
//   node fetch.mjs <url> <outfile>          # save to file (binary safe)
//   node fetch.mjs <url>                    # print body to stdout
//   node fetch.mjs <url> --status           # print "STATUS <code>" only
//   node fetch.mjs <url> --head             # HEAD request, print headers
//
// Exit codes: 0 ok, 1 error, 2 bad args. Follows up to 10 redirects.

import { createWriteStream, mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import https from 'node:https';
import http from 'node:http';

const MAX_REDIRECTS = 10;
const TIMEOUT_MS = 120_000;

const argv = process.argv.slice(2);
const url = argv[0];
const out = argv[1] && !argv[1].startsWith('--') ? argv[1] : null;
const mode = argv.includes('--status')
  ? 'status'
  : argv.includes('--head')
    ? 'head'
    : out
      ? 'file'
      : 'stdout';

if (!url || !/^https?:\/\//.test(url)) {
  console.error('usage: node fetch.mjs <url> [outfile] [--status|--head]');
  process.exit(2);
}

function request(target, redirectsLeft) {
  const lib = target.startsWith('https:') ? https : http;
  const req = lib.get(
    target,
    {
      headers: {
        'user-agent': 'slardar-mod-build/1.0 (+local mod development)',
        accept: '*/*',
      },
    },
    (res) => {
      const code = res.statusCode ?? 0;

      if (code >= 300 && code < 400 && res.headers.location) {
        res.resume();
        if (redirectsLeft <= 0) {
          console.error('ERR too many redirects');
          process.exit(1);
        }
        const next = new URL(res.headers.location, target).toString();
        request(next, redirectsLeft - 1);
        return;
      }

      if (mode === 'status') {
        res.resume();
        console.log(`STATUS ${code}`);
        process.exit(code >= 200 && code < 400 ? 0 : 1);
      }

      if (mode === 'head') {
        console.log(`STATUS ${code}`);
        for (const [k, v] of Object.entries(res.headers)) console.log(`${k}: ${v}`);
        res.resume();
        process.exit(0);
      }

      if (code !== 200) {
        res.resume();
        console.error(`ERR http ${code} for ${target}`);
        process.exit(1);
      }

      // Status goes to stderr so that stdout stays pure body content
      // (callers pipe stdout into ConvertFrom-Json / files).
      console.error(`STATUS ${code}`);

      if (mode === 'file') {
        mkdirSync(dirname(out), { recursive: true });
        const file = createWriteStream(out);
        let bytes = 0;
        res.on('data', (c) => {
          bytes += c.length;
        });
        res.pipe(file);
        file.on('finish', () => {
          file.close(() => {
            console.error(`SAVED ${out} ${bytes} bytes`);
            process.exit(0);
          });
        });
        file.on('error', (e) => {
          console.error(`ERR write ${e.message}`);
          process.exit(1);
        });
      } else {
        res.setEncoding('utf8');
        res.on('data', (c) => process.stdout.write(c));
        res.on('end', () => process.exit(0));
      }
    },
  );

  req.setTimeout(TIMEOUT_MS, () => {
    req.destroy(new Error('timeout'));
  });

  req.on('error', (e) => {
    console.error(`ERR ${e.message}`);
    process.exit(1);
  });
}

request(url, MAX_REDIRECTS);
