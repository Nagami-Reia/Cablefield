import { desktop } from './desktop.mjs';
import { pathToFileURL } from 'node:url';
import { resolve } from 'node:path';
import assert from 'node:assert/strict';
const { chromium } = await import(
  process.argv[3] ? pathToFileURL(resolve(process.argv[3])) : 'playwright-core'
);
const browser = await chromium.launch({
  channel: process.env.CF_BROWSER || 'msedge',
  headless: true,
});
const server = await desktop(process.argv[2], 0);
try {
  const page = await browser.newPage({ viewport: { width: 1366, height: 840 } });
  const errors = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  page.setDefaultTimeout(30000);
  await page.goto('http://127.0.0.1:' + server.address().port);
  const wait = async (s) => page.waitForFunction(s);
  const click = async (selector) => {
    await page.click(selector);
    await page.evaluate(() => chain);
  };
  await wait('document.querySelector("article.relay output")?.textContent.includes("响应成功")');
  assert.equal(await page.locator('article').count(), 2);
  if (process.argv[4]) await page.screenshot({ animations: 'disabled', path: process.argv[4] });
  await click('#compute');
  assert.equal(await page.locator('article').count(), 1);
  await click('#split');
  await click('#wifi');
  await wait('document.querySelector("article.relay output").textContent.includes("连接不可用")');
  await click('#cable');
  await wait('document.querySelector("#notice").textContent.includes("断开")');
  await click('#cable');
  await click('#wifi');
  await click('#fast');
  await wait('document.querySelector("#thermal").textContent.includes("受限")');
  await click('#fast');
  await click('article.relay button');
  await click('article.compute button');
  for (const index of [2, 3]) {
    await click('nav button:nth-child(' + index + ')');
    await click('#compute');
    await click('#relay');
    assert.equal(await page.locator('#split').isDisabled(), index === 3);
    if (index === 2) await click('#split');
    await click('#power');
    await wait('document.querySelector(".empty")?.textContent==="已关机"');
  }
  assert.deepEqual(errors, []);
  console.log(
    'D15 desktop: device selection, launch, focus, split, disconnect, heat, close and shutdown passed',
  );
} finally {
  await browser.close();
  server.close();
}
