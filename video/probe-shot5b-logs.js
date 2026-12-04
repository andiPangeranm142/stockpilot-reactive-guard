// Probe: does ?tab=logs deep-link render the Blockscout Logs tab for the Loop 2 tx?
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
  await page.goto('https://base-sepolia.blockscout.com/tx/0x80b6531c9a3d693e983ca6c3750180c5522af2b742be31b973d1255cce65380d?tab=logs', { waitUntil: 'domcontentloaded', timeout: 90000 });
  await sleep(20000);
  const info = await page.evaluate(() => {
    const tabs = [...document.querySelectorAll('[role="tab"]')].map((t) => ({ name: t.innerText.trim(), selected: t.getAttribute('aria-selected') }));
    const t = document.body.innerText;
    return {
      url: location.href, tabs,
      hasEligibility: t.includes('EligibilityUpdated'),
      hasAsOf: t.includes('1796362396'),
      hasLogsHeading: /Logs\s*\(\d+\)/.test(t),
      snippet: t.slice(t.indexOf('Logs'), t.indexOf('Logs') + 400),
    };
  });
  console.log(JSON.stringify(info, null, 1));
  await page.screenshot({ path: 'clips/shot5b-logs-probe.png' });
  await browser.close(); fwd.close();
})();
