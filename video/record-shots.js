// Records StockPilot Reactive Guard demo clips — REAL screen recordings only.
// Playwright + localhost forwarder to the IPv6-only egress proxy (proven recipe
// from ~/workspace/codegeist/video-recorder/record-demo.js). No login anywhere,
// read-only browsing only. One context (one video file) per shot.
const { chromium } = require('playwright');
const fs = require('fs');
const net = require('net');
const dns = require('dns').promises;
const { execFileSync } = require('child_process');
const path = require('path');

const CLIPS = path.join(__dirname, 'clips');
fs.mkdirSync(CLIPS, { recursive: true });

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const log = (s) => console.log(`[${new Date().toISOString().slice(11, 19)}] ${s}`);

async function startForwarder(localPort = 3129) {
  const raw = process.env.https_proxy || process.env.HTTPS_PROXY || '';
  const u = new URL(raw);
  const target = await dns.lookup(u.hostname, { family: 6 });
  const server = net.createServer((client) => {
    const upstream = net.connect({ host: target.address, port: Number(u.port) || 3128 });
    client.pipe(upstream);
    upstream.pipe(client);
    const onErr = () => { client.destroy(); upstream.destroy(); };
    client.on('error', onErr);
    upstream.on('error', onErr);
  });
  await new Promise((resolve, reject) => {
    server.listen(localPort, '127.0.0.1', resolve);
    server.on('error', reject);
  });
  return server;
}

async function waitText(page, texts, timeout = 60000) {
  // innerText applies CSS text-transform (the scores <th> renders "Freshness"
  // as "FRESHNESS"), so compare case-insensitively.
  await page.waitForFunction(
    (ts) => {
      const t = document.body.innerText.toLowerCase();
      return ts.some((x) => t.includes(x.toLowerCase()));
    },
    texts, { timeout },
  );
}

async function slowScroll(page, steps = 5, dy = 300, pause = 800) {
  for (let i = 0; i < steps; i += 1) {
    await page.mouse.wheel(0, dy);
    await sleep(pause);
  }
}

async function scrollToText(page, text, timeout = 30000) {
  const loc = page.locator(`text=${text}`).first();
  await loc.waitFor({ state: 'visible', timeout });
  await loc.scrollIntoViewIfNeeded();
  await sleep(1200);
  return loc;
}

const GUARD = 'https://andipangeranm142.github.io/stockpilot-reactive-guard/';
const STOCKPILOT = 'https://andipangeranm142.github.io/stockpilot/';
const REPO_GUARD = 'https://github.com/andiPangeranm142/stockpilot-reactive-guard';

const SHOTS = [
  {
    name: 'shot1', secs: 28, url: STOCKPILOT,
    async run(page) {
      await waitText(page, ['Freshness']);
      await sleep(2500);
      // Report which freshness/NAV elements are actually on screen.
      const probe = await page.evaluate(() => {
        const t = document.body.innerText;
        const tl = t.toLowerCase();
        const found = {};
        for (const k of ['Freshness', 'NAV', 'Scores', 'stale', 'Fresh', 'score', 'Updated', 'as of', 'As of']) {
          found[k] = tl.includes(k.toLowerCase());
        }
        // Visible headings
        const heads = [...document.querySelectorAll('h1,h2,h3')].map((h) => h.innerText.trim()).filter(Boolean).slice(0, 20);
        return { found, heads, len: t.length };
      });
      log(`shot1 probe: ${JSON.stringify(probe)}`);
      await scrollToText(page, 'Freshness').catch(() => {});
      await slowScroll(page, 5, 320, 900);
      await sleep(3000);
      await page.evaluate(() => window.scrollTo({ top: 0, behavior: 'smooth' }));
      await sleep(2500);
    },
  },
  {
    name: 'shot2', secs: 26, url: 'https://github.com/andiPangeranm142/stockpilot/blob/main/agent/stockpilot/api_client.py',
    async run(page) {
      await waitText(page, ['seven days', 'stale']);
      await sleep(2000);
      // Scroll to the 7-day rule lines (STALENESS_LIMIT / "older than 7 days").
      try {
        await scrollToText(page, 'STALENESS_LIMIT');
      } catch {
        await scrollToText(page, 'older than 7 days');
      }
      await sleep(4000);
      await slowScroll(page, 2, 200, 900);
      await sleep(3000);
    },
  },
  {
    name: 'shot3a', secs: 28, url: GUARD,
    async run(page) {
      await waitText(page, ['registry', 'guard', 'executor'], 90000);
      await sleep(3000);
      await slowScroll(page, 6, 350, 900);
      await sleep(3000);
    },
  },
  {
    name: 'shot3b', secs: 22, url: REPO_GUARD,
    async run(page) {
      await waitText(page, ['src', 'loops', 'test'], 90000);
      await sleep(2500);
      await slowScroll(page, 5, 320, 900);
      await sleep(3000);
    },
  },
  {
    name: 'shot4a', secs: 22, url: GUARD,
    async run(page) {
      await waitText(page, ['Loop 3'], 90000);
      await sleep(2000);
      await scrollToText(page, 'Loop 3');
      await sleep(5000); // hold on the card / PAUSED pill
      await slowScroll(page, 1, 150, 800);
      await sleep(4000);
    },
  },
  {
    name: 'shot4b', secs: 28, url: 'https://base-sepolia.blockscout.com/tx/0xf14b9144e7fb67a05ffb4c623e5c414ea3c16cd190795b0b91308a72c5c7a28e',
    async run(page) {
      await waitText(page, ['Success'], 90000);
      const hasBlock = await page.evaluate(() => document.body.innerText.includes('67203519'));
      log(`shot4b block 67203519 visible: ${hasBlock}`);
      await sleep(2500);
      await slowScroll(page, 5, 350, 900);
      await sleep(3000);
    },
  },
  {
    name: 'shot4c', secs: 20, url: 'https://lasna.reactscan.net/tx/0x0992ec30f237aff5d473cb89b60260c7a8b9bdab9ee972305b239e5a68dcdb4b',
    async run(page) {
      await waitText(page, ['Success', '0x0992ec30', 'Transaction'], 90000);
      await sleep(3000);
      await slowScroll(page, 2, 300, 900);
      await sleep(4000);
    },
  },
  {
    name: 'shot5a', secs: 22, url: GUARD,
    async run(page) {
      await waitText(page, ['Loop 2'], 90000);
      await sleep(2000);
      await scrollToText(page, 'Loop 2');
      await sleep(6000); // hold on the card
      await slowScroll(page, 1, 150, 800);
      await sleep(3000);
    },
  },
  {
    name: 'shot5b', secs: 28, url: 'https://base-sepolia.blockscout.com/tx/0x80b6531c9a3d693e983ca6c3750180c5522af2b742be31b973d1255cce65380d',
    async run(page) {
      await waitText(page, ['Success'], 90000);
      await sleep(2000);
      // Open the Logs tab (read-only view switch) and verify the event.
      const logsTab = page.getByRole('tab', { name: /Logs/i }).first();
      if (await logsTab.isVisible({ timeout: 8000 }).catch(() => false)) {
        await logsTab.click();
        log('shot5b: clicked Logs tab');
      } else {
        const link = page.locator('text=Logs').first();
        if (await link.isVisible({ timeout: 5000 }).catch(() => false)) {
          await link.click();
          log('shot5b: clicked Logs link');
        } else {
          log('shot5b: NO Logs tab/link found');
        }
      }
      await sleep(4000);
      const probe = await page.evaluate(() => {
        const t = document.body.innerText;
        return {
          eligibilityUpdated: t.includes('EligibilityUpdated'),
          asOfNumber: t.includes('1796362396'),
          asOfWord: t.includes('asOf'),
          logsVisible: /Logs/i.test(t),
        };
      });
      log(`shot5b probe: ${JSON.stringify(probe)}`);
      await sleep(5000); // hold so the logs are on screen
    },
  },
  {
    name: 'shot5c', secs: 20, url: 'https://github.com/andiPangeranm142/stockpilot-reactive-guard/blob/main/loops/loop-2.json',
    async run(page) {
      await waitText(page, ['governingAsOf', '1796362396'], 90000);
      await sleep(2000);
      try { await scrollToText(page, 'governingAsOf'); } catch { /* already visible */ }
      await sleep(5000);
    },
  },
  {
    name: 'shot6a', secs: 22, url: GUARD,
    async run(page) {
      await waitText(page, ['NVDAc', 'INTCc'], 90000);
      await sleep(2000);
      try { await scrollToText(page, 'NVDAc'); } catch { /* fallback below */ }
      await sleep(5000); // hold on holdings rows
      await slowScroll(page, 1, 200, 800);
      await sleep(3000);
    },
  },
  {
    name: 'shot6b', secs: 20, url: 'https://base-sepolia.blockscout.com/tx/0x5a231c3c7816e5e6061142cef9dc076a986dae5cf90a3527e598053d64dc8e3f',
    async run(page) {
      await waitText(page, ['Success'], 90000);
      const hasBlock = await page.evaluate(() => document.body.innerText.includes('67203778'));
      log(`shot6b block 67203778 visible: ${hasBlock}`);
      await sleep(2500);
      await slowScroll(page, 3, 300, 900);
      await sleep(3000);
    },
  },
  {
    name: 'shot6c', secs: 20, url: 'https://base-sepolia.blockscout.com/tx/0xc018b7f1d2c6b711a7bb6bf0c90560609d59983a5d2cf8e739cf416f06f4e64d',
    async run(page) {
      await waitText(page, ['Success'], 90000);
      const hasBlock = await page.evaluate(() => document.body.innerText.includes('67204044'));
      log(`shot6c block 67204044 visible: ${hasBlock}`);
      await sleep(2500);
      await slowScroll(page, 3, 300, 900);
      await sleep(3000);
    },
  },
];

(async () => {
  const forwarder = await startForwarder();
  const browser = await chromium.launch({ headless: true, proxy: { server: 'http://127.0.0.1:3129' } });
  const results = [];
  for (const shot of SHOTS) {
    const outWebm = path.join(CLIPS, `${shot.name}.webm`);
    const outMp4 = path.join(CLIPS, `${shot.name}.mp4`);
    let ok = false; let lastErr = '';
    for (let attempt = 1; attempt <= 3 && !ok; attempt += 1) {
      const context = await browser.newContext({
        viewport: { width: 1920, height: 1080 },
        ignoreHTTPSErrors: true,
        recordVideo: { dir: CLIPS, size: { width: 1920, height: 1080 } },
      });
      const page = await context.newPage();
      try {
        log(`${shot.name} attempt ${attempt}: goto ${shot.url}`);
        await page.goto(shot.url, { waitUntil: 'domcontentloaded', timeout: 90000 });
        await sleep(1500);
        await shot.run(page);
        ok = true;
      } catch (err) {
        lastErr = String(err && err.message ? err.message : err).split('\n')[0];
        log(`${shot.name} attempt ${attempt} FAILED: ${lastErr}`);
        try {
          await page.screenshot({ path: path.join(CLIPS, `${shot.name}-err${attempt}.png`) });
        } catch { /* ignore */ }
      } finally {
        const video = page.video();
        await context.close();
        if (ok && video) {
          const tmp = await video.path().catch(() => null);
          if (tmp && fs.existsSync(tmp)) {
            fs.renameSync(tmp, outWebm);
            // Convert to mp4 (H.264) for the parent's ffmpeg assembly.
            execFileSync('ffmpeg', ['-y', '-v', 'error', '-i', outWebm, '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-c:a', 'aac', outMp4]);
            fs.unlinkSync(outWebm);
            log(`${shot.name}: saved ${outMp4}`);
          }
        } else if (video) {
          const tmp = await video.path().catch(() => null);
          if (tmp && fs.existsSync(tmp)) fs.unlinkSync(tmp);
        }
      }
      if (!ok) await sleep(3000);
    }
    results.push({ name: shot.name, ok, err: ok ? '' : lastErr });
  }
  await browser.close();
  forwarder.close();
  log('=== SUMMARY ===');
  for (const r of results) log(`${r.name}: ${r.ok ? 'OK' : `FAILED — ${r.err}`}`);
  process.exit(results.some((r) => !r.ok) ? 3 : 0);
})();
