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
  await page.goto('https://andipangeranm142.github.io/stockpilot/', { waitUntil: 'domcontentloaded', timeout: 90000 });
  await sleep(15000);
  const info = await page.evaluate(() => {
    const ths = [...document.querySelectorAll('.scores-table th')];
    return ths.map((th) => {
      const cs = getComputedStyle(th);
      const r = th.getBoundingClientRect();
      return { text: th.textContent, display: cs.display, visibility: cs.visibility, opacity: cs.opacity, w: Math.round(r.width), h: Math.round(r.height), x: Math.round(r.x), fontSize: cs.fontSize, color: cs.color };
    });
  });
  console.log(JSON.stringify(info, null, 1));
  // Also: what does innerText of the scores table itself give?
  const t = await page.evaluate(() => {
    const tbl = document.querySelector('.scores-table');
    return { tableInnerText: tbl.innerText.slice(0, 300), tableTextContent: tbl.textContent.slice(0, 200), firstRowInnerText: tbl.querySelector('tbody tr') ? tbl.querySelector('tbody tr').innerText : null };
  });
  console.log(JSON.stringify(t, null, 1));
  await browser.close(); fwd.close();
})();
