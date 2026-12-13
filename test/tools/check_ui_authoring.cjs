const { spawn } = require('node:child_process');
const fs = require('node:fs/promises');
const path = require('node:path');
const assert = require('node:assert/strict');
const { chromium } = require('playwright');

async function run() {
  const root = path.resolve(__dirname, '../..');
  const results = path.resolve(process.env.METRO_TEST_RESULTS || path.join(root, 'test', 'results'));
  await fs.mkdir(results, { recursive: true });
  const fixture = await fs.mkdtemp(path.join(results, 'ui-authoring-'));
  await fs.cp(path.join(root, 'Game', 'content'), path.join(fixture, 'content'), { recursive: true });
  await fs.cp(path.join(root, 'Game', 'assets', 'textures'), path.join(fixture, 'assets', 'textures'), { recursive: true });
  const server = spawn(process.env.METRO_EDITOR_PYTHON || 'python', ['-u', '-c', [
    'import sys, pathlib, server',
    'server.GAME = pathlib.Path(sys.argv[1])',
    'server.Handler.token = "fixture"',
    'app = server.ThreadingHTTPServer(("127.0.0.1", 0), server.Handler)',
    'print(app.server_port, flush=True)',
    'app.serve_forever()',
  ].join('\n'), fixture], { cwd: path.join(root, 'tools', 'editors'), stdio: ['ignore', 'pipe', 'inherit'] });
  let browser;
  try {
    const port = await new Promise((resolve, reject) => {
      const timeout = setTimeout(() => reject(Error('editor service startup timed out')), 10000);
      server.stdout.once('data', value => { clearTimeout(timeout); resolve(Number(String(value).trim())); });
      server.once('error', error => { clearTimeout(timeout); reject(error); });
      server.once('exit', code => { clearTimeout(timeout); reject(Error('editor service exited: ' + code)); });
    });
    browser = await chromium.launch({ executablePath: process.env.METRO_BROWSER, headless: true });
    const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto('http://127.0.0.1:' + port);
    await page.waitForFunction(() => Boolean(S.project?.token));
    await page.getByRole('button', { name: 'UI 编辑', exact: true }).click();
    await page.locator('#uiView').waitFor();
    const preview = page.locator('#uiPreview');
    await preview.click();
    const settings = page.locator('#uiCanvas [data-ui-id="pnl_settings"]');
    await settings.waitFor({ state: 'hidden' });
    await page.locator('#uiCanvas [data-ui-id="btn_settings"]').click();
    await settings.waitFor({ state: 'visible' });
    await page.locator('#uiCanvas [data-ui-id="btn_close"]').click();
    await settings.waitFor({ state: 'hidden' });
    await preview.click();
    await page.locator('#uiElements').getByRole('button', { name: 'lbl_title', exact: true }).click();
    await page.locator('#uiElements').getByRole('button', { name: 'btn_close', exact: true }).click({ modifiers: ['Control'] });
    await page.locator('#uiScale').fill('1.2');
    await page.locator('#uiApplyScale').click();
    const [saved] = await Promise.all([
      page.waitForResponse(r => r.url().endsWith('/api/ui-layout') && r.request().method() === 'POST'),
      page.locator('#saveAll').click(),
    ]);
    assert.equal(saved.ok(), true);
    const data = JSON.parse(await fs.readFile(path.join(fixture, 'content', 'ui_layout.json'), 'utf8'));
    assert.equal(data.elements.find(e => e.id === 'btn_close').rect[2], 163.2);
    const [exported] = await Promise.all([
      page.waitForResponse(r => r.url().endsWith('/api/ui-export')),
      page.locator('#uiExport').click(),
    ]);
    assert.equal(exported.ok(), true);
    const output = path.join(fixture, 'scenes', 'ui', 'generated', 'settings_demo.tscn');
    assert.match(await fs.readFile(output, 'utf8'), /target_panel = NodePath/);
    await page.getByRole('button', { name: '地图编辑', exact: true }).click();
    await page.locator('#networkView').waitFor();
    assert.equal(await page.locator('#uiView').isHidden(), true);
    assert.deepEqual(errors, []);
    console.log('UI_AUTHORING_BROWSER_OK: ' + output);
  } finally {
    if (browser) await browser.close();
    server.kill();
  }
}

run().catch(error => { console.error(error); process.exitCode = 1; });
