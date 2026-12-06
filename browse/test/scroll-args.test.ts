/**
 * `scroll <sel>` scrolls that element into view whether or not --times and
 * --wait come with it; the selector is never mistaken for a flag value.
 *
 * The tab is a recording stand-in: what this protects is which argument
 * reaches scrollIntoViewIfNeeded. A real page added nothing but Playwright's
 * stability wait, which timed out at random on CI runners.
 */

import { describe, expect, test } from 'bun:test';

import { handleWriteCommand } from '../src/write-commands';

function recordingTab() {
  const calls: string[] = [];
  const locator = (sel: string) => ({
    scrollIntoViewIfNeeded: async () => { calls.push(`into-view ${sel}`); },
  });
  const frame = {
    evaluate: async () => { calls.push('page-bottom'); },
    locator,
  };
  const session = {
    getPage: () => frame,
    getActiveFrameOrPage: () => frame,
    getFrame: () => null,
    resolveRef: async (sel: string) => ({ locator: locator(sel) }),
  };
  const bm = { resolveRef: (sel: string) => session.resolveRef(sel) };
  return { calls, session: session as any, bm: bm as any };
}

describe('scroll selector parsing', () => {
  test.each([
    [['#far'], 'Scrolled #far into view', ['into-view #far']],
    [['#far', '--times', '3', '--wait', '1'], 'Scrolled 3 times (#far) with 1ms delay', ['into-view #far', 'into-view #far', 'into-view #far']],
    [['--times', '2', '--wait', '1', '#far'], 'Scrolled 2 times (#far) with 1ms delay', ['into-view #far', 'into-view #far']],
    [[], 'Scrolled to bottom', ['page-bottom']],
    [['--times', '2', '--wait', '1'], 'Scrolled 2 times with 1ms delay', ['page-bottom', 'page-bottom']],
  ])('scroll %j', async (args, expected, calls) => {
    const tab = recordingTab();
    const out = await handleWriteCommand('scroll', [...args], tab.session, tab.bm);
    expect(out).toBe(expected);
    expect(tab.calls).toEqual(calls);
  });
});
