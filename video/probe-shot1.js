// Diagnostic: why doesn't "Freshness" appear in innerText on the StockPilot page?
const { chromium } = require('playwright');
const net = require('net');
const dns = require('dns').promises;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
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
(async () => {
  const fwd = await startForwarder();
  const browser = await chromium.launch({ headless: true, proxy: { server: 'http://127.0.0.1:3129' } });
  const ctx = await browser.newContext({ viewport: { width: 1920, height: 1080 }, ignoreHTTPSErrors: true });
  const page = await ctx.newPage();
  page.on('console', (m) => { if (m.type() === 'error') console.log('CONSOLE-ERR:', m.text().slice(0, 200)); });
  page.on('pageerror', (e) => console.log('PAGEERROR:', String(e).slice(0, 300)));
  page.on('requestfailed', (r) => console.log('REQFAIL:', r.url().slice(0, 120), r.failure() && r.failure().errorText));
  page.on('response', (r) => { if (r.status() >= 400) console.log('HTTP', r.status(), r.url().slice(0, 120)); });
  const t0 = Date.now();
  await page.goto('https://andipangeranm142.github.io/stockpilot/', { waitUntil: 'domcontentloaded', timeout: 90000 });
  console.log('goto done in', Date.now() - t0, 'ms');
  for (let i = 0; i < 12; i += 1) {
    await sleep(5000);
    const s = await page.evaluate(() => {
      const db = document.getElementById('decision-body');
      const de = document.getElementById('decision-empty');
      const sb = document.getElementById('scores-body');
      return {
        t: Math.round(performance.now() / 1000),
        innerLen: document.body.innerText.length,
        hasFreshness: document.body.innerText.includes('Freshness'),
        hasScores: document.body.innerText.includes('Token scores'),
        decisionBodyHidden: db ? db.classList.contains('hidden') : 'no-el',
        decisionEmptyHidden: de ? de.classList.contains('hidden') : 'no-el',
        scoresRows: sb ? sb.children.length : 'no-el',
        textContentHasFreshness: document.body.textContent.includes('Freshness'),
      };
    });
    console.log(JSON.stringify(s));
    if (s.hasFreshness) break;
  }
  await browser.close(); fwd.close();
})();
