// Retakes: shot4c (Reactscan never finished loading in take 1) and
// shot5b (take 1 shows the decoded EligibilityUpdated call under Details,
// not the Logs tab). Same Playwright + forwarder recipe as record-shots.js.
// Outputs shot4c-take2.mp4 / shot5b-take2.mp4 — originals are NOT overwritten.
const { chromium } = require('playwright');
const fs = require('fs');
const net = require('net');
const dns = require('dns').promises;
const { execFileSync } = require('child_process');
const path = require('path');

const CLIPS = path.join(__dirname, 'clips');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const log = (s) => console.log(`[${new Date().toISOString().slice(11, 19)}] ${s}`);

async function startForwarder(localPort = 3129) {
  const raw = process.env.https_proxy || process.env.HTTPS_PROXY || '';
  const u = new URL(raw);
  const target = await dns.lookup(u.hostname, { family: 6 });
  const server = net.createServer((client) => {
    const upstream = net.connect({ host: target.address, port: Number(u.port) || 3128 });
    client.pipe(upstream); upstream.pipe(client);
    const onErr = () => { client.destroy(); upstream.destroy(); };
    client.on('error', onErr); upstream.on('error', onErr);
  });
  await new Promise((resolve, reject) => { server.listen(localPort, '127.0.0.1', resolve); server.on('error', reject); });
  return server;
}

async function waitTextLower(page, texts, timeout = 90000) {
  await page.waitForFunction(
    (ts) => { const t = document.body.innerText.toLowerCase(); return ts.some((x) => t.includes(x.toLowerCase())); },
    texts, { timeout },
  );
}

const SHOTS = [
  {
    name: 'shot4c-take2', url: 'https://lasna.reactscan.net/tx/0x0992ec30f237aff5d473cb89b60260c7a8b9bdab9ee972305b239e5a68dcdb4b',
    async run(page) {
      // Take 1 never got past "Fetching transaction data" in 18s.
      // Wait up to 150s for the real overview (status text) to render.
      try {
        await waitTextLower(page, ['Success'], 150000);
        log('shot4c-take2: "Success" visible');
      } catch {
        const state = await page.evaluate(() => ({
          fetching: document.body.innerText.includes('Fetching transaction data'),
          len: document.body.innerText.length,
        }));
        log(`shot4c-take2: Success never appeared; state=${JSON.stringify(state)}`);
        throw new Error('Reactscan tx overview never rendered (still fetching after 150s)');
      }
      await sleep(3000);
      await page.mouse.wheel(0, 300); await sleep(900);
      await page.mouse.wheel(0, 300); await sleep(900);
      await sleep(5000); // hold on the tx overview
    },
  },
  {
    name: 'shot5b-take2', url: 'https://base-sepolia.blockscout.com/tx/0x80b6531c9a3d693e983ca6c3750180c5522af2b742be31b973d1255cce65380d',
    async run(page) {
      await waitTextLower(page, ['Success'], 90000);
      await sleep(2000);
      const logsTab = page.getByRole('tab', { name: /Logs/i }).first();
      if (await logsTab.isVisible({ timeout: 8000 }).catch(() => false)) {
        await logsTab.click();
        log('shot5b-take2: clicked Logs tab');
      } else {
        const link = page.locator('text=Logs').first();
        await link.click({ timeout: 8000 });
        log('shot5b-take2: clicked Logs link');
      }
      // Wait for the decoded log to actually render (take 1 probed too early).
      await waitTextLower(page, ['EligibilityUpdated'], 90000);
      const probe = await page.evaluate(() => {
        const t = document.body.innerText;
        return { eligibilityUpdated: t.includes('EligibilityUpdated'), asOfNumber: t.includes('1796362396') };
      });
      log(`shot5b-take2 probe: ${JSON.stringify(probe)}`);
      if (!probe.asOfNumber) throw new Error('EligibilityUpdated visible but asOf 1796362396 NOT on screen');
      await sleep(8000); // hold on the decoded log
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
    for (let attempt = 1; attempt <= 2 && !ok; attempt += 1) {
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
        try { await page.screenshot({ path: path.join(CLIPS, `${shot.name}-err${attempt}.png`) }); } catch { /* ignore */ }
      } finally {
        const video = page.video();
        await context.close();
        if (ok && video) {
          const tmp = await video.path().catch(() => null);
          if (tmp && fs.existsSync(tmp)) {
            fs.renameSync(tmp, outWebm);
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
  log('=== RETAKE SUMMARY ===');
  for (const r of results) log(`${r.name}: ${r.ok ? 'OK' : `FAILED — ${r.err}`}`);
  process.exit(results.some((r) => !r.ok) ? 3 : 0);
})();
