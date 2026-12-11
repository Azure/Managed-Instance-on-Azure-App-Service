const http = require('node:http');
const os = require('node:os');
const { execFile } = require('node:child_process');
const { promisify } = require('node:util');

const port = process.env.PORT || 8080;
const runFile = promisify(execFile);
const commandOptions = { encoding: 'utf8', timeout: 5000, windowsHide: true, maxBuffer: 64 * 1024 };

function escapeHtml(value) {
  return String(value).replace(/[&<>"']/g, (character) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  })[character]);
}

async function getWindowsVersion() {
  if (process.platform !== 'win32') {
    return null;
  }

  try {
    const { stdout } = await runFile('reg.exe', [
      'query', 'HKLM\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion',
    ], commandOptions);
    const values = {};
    for (const line of stdout.split(/\r?\n/)) {
      const match = line.match(/^\s*(\w+)\s+REG_(?:SZ|DWORD)\s+(.+?)\s*$/);
      if (match) {
        values[match[1]] = match[2];
      }
    }

    const ubr = /^0x[0-9a-f]+$|^\d+$/i.test(values.UBR || '')
      ? Number(values.UBR)
      : NaN;
    const build = values.CurrentBuildNumber || values.CurrentBuild;
    if (!/^\d+$/.test(build || '') || !Number.isSafeInteger(ubr) || ubr < 0) {
      throw new Error('Windows registry did not provide a valid build and UBR.');
    }

    return {
      build: `${build}.${ubr}`,
      ubr: String(ubr),
      release: values.DisplayVersion || values.ReleaseId || 'Not reported',
    };
  } catch (error) {
    console.warn(`Windows version detection failed: ${error.message}`);
    return { build: 'Unavailable - registry query failed', ubr: 'Unavailable', release: 'Unavailable' };
  }
}

// Probe Windows version once; live system statistics are sampled per request.
const windowsInfo = getWindowsVersion();

function formatBytes(bytes) {
  return `${(bytes / (1024 ** 3)).toFixed(2)} GB`;
}

function formatUptime(seconds) {
  const minutes = Math.floor(seconds / 60);
  return `${Math.floor(minutes / 1440)}d ${Math.floor(minutes / 60) % 24}h ${minutes % 60}m`;
}

function rows(entries) {
  return entries.map(([label, value]) => `
    <div class="detail"><dt>${escapeHtml(label)}</dt><dd>${escapeHtml(value)}</dd></div>`).join('');
}

function renderPage(windows) {
  const cpus = os.cpus();
  const totalMemory = os.totalmem();
  const freeMemory = os.freemem();
  const usedPercent = totalMemory > 0
    ? Math.max(0, Math.min(100, Math.round((1 - freeMemory / totalMemory) * 100)))
    : 0;
  const operatingSystem = [
    ['OS', os.version()],
    ['Kernel release', os.release()],
    ['Platform / architecture', `${os.platform()} / ${os.arch()}`],
    ...(windows ? [
      ['Windows build + UBR', windows.build],
      ['Update Build Revision (UBR)', windows.ubr],
      ['Windows release', windows.release],
    ] : [['Update Build Revision (UBR)', 'Not applicable - Windows only']]),
    ['Hostname', os.hostname()],
    ['System uptime', formatUptime(os.uptime())],
  ];

  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="color-scheme" content="dark">
  <title>System Overview</title>
  <style>
    :root { color-scheme: dark; font-family: system-ui, -apple-system, "Segoe UI", sans-serif; }
    * { box-sizing: border-box; }
    body { margin: 0; min-height: 100vh; color: #e7edf8; background: #0b1120;
      background-image: radial-gradient(ellipse at 10% 0%, #183451 0, transparent 55%); }
    main { max-width: 1160px; margin: auto; padding: 64px 24px 32px; }
    .eyebrow { color: #70d9cd; text-transform: uppercase; letter-spacing: .18em; font-size: .75rem; font-weight: 700; }
    header { display: flex; align-items: center; justify-content: space-between; gap: 24px; margin-bottom: 36px; }
    h1 { font-size: clamp(2rem, 5vw, 3rem); letter-spacing: -.045em; margin: 10px 0; }
    .subtitle, footer { color: #a4b4cd; line-height: 1.6; }
    .subtitle { margin: 0; }
    .badge { display: inline-flex; gap: 9px; align-items: center; white-space: nowrap;
      padding: 9px 14px; border: 1px solid #30635f; border-radius: 999px; background: #123333; color: #a0f0d7; font-size: .8rem; }
    .dot { width: 7px; height: 7px; background: #74e6bd; border-radius: 50%; }
    .grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 20px; }
    .card { background: #121e30; border: 1px solid #2a3a53; border-radius: 18px; padding: 26px; box-shadow: 0 12px 30px #0002; }
    .wide { grid-column: 1 / -1; }
    h2 { font-size: 1.05rem; font-weight: 650; margin: 0 0 20px; display: flex; align-items: center; gap: 12px; }
    .icon { display: inline-grid; place-items: center; border-radius: 10px; height: 34px; min-width: 34px;
      font: 700 .8rem ui-monospace, monospace; background: #213e58; color: #8ad7ff; }
    dl { margin: 0; }
    .detail { display: grid; grid-template-columns: minmax(0, 1fr) minmax(0, 1.4fr); gap: 18px;
      padding: 13px 0; border-top: 1px solid #27354b; font-size: .875rem; line-height: 1.5; }
    dt { color: #a4b4cd; }
    dd { margin: 0; text-align: right; overflow-wrap: anywhere; font-family: ui-monospace, Consolas, monospace; }
    .hardware { display: grid; grid-template-columns: 1fr 1fr; gap: 32px; }
    .memory-label { display: flex; justify-content: space-between; gap: 16px; color: #a4b4cd; font-size: .875rem; margin: 16px 0 10px; }
    meter { width: 100%; height: 16px; accent-color: #70d9cd; }
    .note { color: #a4b4cd; font-size: .8rem; line-height: 1.6; margin-bottom: 0; }
    footer { display: flex; justify-content: space-between; gap: 16px; margin-top: 24px; font-size: .75rem; }
    @media (max-width: 720px) {
      main { padding: 32px 16px; }
      header { align-items: flex-start; flex-direction: column; }
      .grid, .hardware { grid-template-columns: 1fr; }
      .card { padding: 20px; }
      footer { flex-direction: column; }
    }
  </style>
</head>
<body>
  <main>
    <header>
      <div>
        <div class="eyebrow">Environment diagnostics</div>
        <h1>System overview<span style="color: #70d9cd">.</span></h1>
        <p class="subtitle">A snapshot of the machine powering this app.</p>
      </div>
      <span class="badge"><span class="dot" aria-hidden="true"></span>Server responding</span>
    </header>
    <div class="grid">
      <section class="card" aria-labelledby="runtime-title">
        <h2 id="runtime-title"><span class="icon" aria-hidden="true">&gt;_</span>Runtime environment</h2>
        <dl>${rows([
          ['Node.js', process.version],
          ['V8 engine', process.versions.v8],
          ['OpenSSL', process.versions.openssl || 'Not available'],
          ['Process architecture', process.arch],
          ['Process ID', process.pid],
          ['App uptime', formatUptime(process.uptime())],
        ])}</dl>
        <p class="note">Refresh to update live system statistics.</p>
      </section>
      <section class="card" aria-labelledby="os-title">
        <h2 id="os-title"><span class="icon" aria-hidden="true">OS</span>Operating system</h2>
        <dl>${rows(operatingSystem)}</dl>
      </section>
      <section class="card wide" aria-labelledby="hardware-title">
        <h2 id="hardware-title"><span class="icon" aria-hidden="true">HW</span>Compute &amp; memory</h2>
        <div class="hardware">
          <dl>${rows([
            ['CPU', cpus[0]?.model || 'Not reported'],
            ['Logical processors', cpus.length],
            ['Node.js memory (RSS)', formatBytes(process.memoryUsage().rss)],
          ])}</dl>
          <div>
            <dl>${rows([
              ['System memory', formatBytes(totalMemory)],
              ['Available memory', formatBytes(freeMemory)],
            ])}</dl>
            <div class="memory-label"><label for="memory">System memory in use</label><span>${usedPercent}%</span></div>
            <meter id="memory" min="0" max="100" value="${usedPercent}">${usedPercent}%</meter>
          </div>
        </div>
        <p class="note">Values reflect the host or container visible to Node.js, not necessarily your App Service plan quota.</p>
      </section>
    </div>
    <footer>
      <span>Snapshot: ${escapeHtml(new Date().toISOString())}</span>
      <span>Diagnostic information - restrict access before sharing publicly.</span>
    </footer>
  </main>
</body>
</html>`;
}

const server = http.createServer(async (request, response) => {
  try {
    const windows = await windowsInfo;
    const page = renderPage(windows);
    response.writeHead(200, {
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'no-store',
      'X-Content-Type-Options': 'nosniff',
    });
    response.end(page);
  } catch (error) {
    console.error('Unable to render system information:', error);
    response.writeHead(500, { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-store' });
    response.end('Unable to load system information. Check the server logs for details.');
  }

  console.log(`${new Date().toISOString()} ${request.method} ${response.statusCode}`);
});

server.listen(port, () => {
  console.log(`${new Date().toISOString()} Server started with Node.js ${process.version}`);
  const address = server.address();
  console.log(`Listening on ${typeof address === 'string' ? address : address.port}`);
});
