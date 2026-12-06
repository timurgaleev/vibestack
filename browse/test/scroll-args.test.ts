/**
 * `scroll <sel>` scrolls that element into view whether or not --times and
 * --wait come with it; the selector is never mistaken for a flag value.
 */

import { afterAll, beforeAll, describe, expect, test } from 'bun:test';
import * as fs from 'node:fs';
import { chromium, type Browser, type Page } from 'playwright';

import { TabSession } from '../src/tab-session';
import { handleWriteCommand } from '../src/write-commands';

const chromiumPath = (() => { try { return chromium.executablePath(); } catch { return ''; } })();

describe.skipIf(!chromiumPath || !fs.existsSync(chromiumPath))('scroll selector parsing (real Chromium)', () => {
  let browser: Browser;

  beforeAll(async () => {
    browser = await chromium.launch({ headless: true });
  });

  afterAll(async () => {
    await browser?.close();
  });

  async function scroll(args: string[]): Promise<{ out: string; page: Page }> {
    const page = await browser.newPage({ viewport: { width: 800, height: 600 } });
    await page.setContent('<div style="height:3000px"></div><p id="far">far</p><div style="height:3000px"></div>');
    const session = new TabSession(page);
    const bm = { resolveRef: (sel: string) => session.resolveRef(sel) } as any;
    const out = await handleWriteCommand('scroll', args, session, bm);
    return { out, page };
  }

  test.each([
    [['#far'], 'Scrolled #far into view'],
    [['#far', '--times', '3', '--wait', '1'], 'Scrolled 3 times (#far) with 1ms delay'],
    [['--times', '2', '--wait', '1', '#far'], 'Scrolled 2 times (#far) with 1ms delay'],
  ])('scroll %j targets the selector', async (args, expected) => {
    const { out, page } = await scroll(args);
    expect(out).toBe(expected);
    // In view, not at the very bottom of the 6000px page.
    const y = await page.evaluate(() => window.scrollY);
    expect(y).toBeGreaterThan(1000);
    expect(y).toBeLessThan(5000);
    await page.close();
  });
});
