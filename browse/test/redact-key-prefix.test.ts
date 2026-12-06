/**
 * cookies and storage redact values by known credential prefix even when the
 * name says nothing. Google API keys and OAuth access tokens start with "AQ.".
 */
import { describe, expect, test } from 'bun:test';
import { handleReadCommand } from '../src/read-commands';

const KEY = 'AQ.Ab8RN6KhZqL0p3vX9sYtWmQe4uJcFdGh';

function sessionWith(cookies: unknown[], storage: Record<string, string>) {
  const page = {
    context: () => ({ cookies: async () => cookies }),
    evaluate: async () => ({ localStorage: { ...storage }, sessionStorage: {} }),
  };
  return { getPage: () => page, getActiveFrameOrPage: () => page } as any;
}

describe('AQ. key prefix redaction', () => {
  test('cookies hides an AQ. value under a neutral name', async () => {
    const out = await handleReadCommand('cookies', [], sessionWith([{ name: 'pref', value: KEY, domain: 'example.test', path: '/' }], {}));
    expect(out).not.toContain(KEY);
    expect(out).toContain(`[REDACTED — ${KEY.length} chars]`);
  });

  test('storage hides an AQ. value under a neutral key', async () => {
    const out = await handleReadCommand('storage', [], sessionWith([], { pref: KEY, note: 'AQUA is a colour' }));
    expect(out).not.toContain(KEY);
    expect(out).toContain(`[REDACTED — ${KEY.length} chars]`);
    expect(out).toContain('AQUA is a colour');
  });
});
