/**
 * The daemon's random port never lands on one Chromium refuses to load
 * (net::ERR_UNSAFE_PORT): its own browser could not open the pages it serves.
 */
import { expect, spyOn, test } from 'bun:test';

process.env.BROWSE_PARENT_PID = '0';
const { __testInternals__ } = await import('../src/server');

test('a random draw on Chromium-blocked port 10080 is redrawn', async () => {
  const MIN = 10000;
  const span = 49151 - MIN;
  const draws = [(10080 - MIN + 0.5) / span];
  const real = Math.random;
  const random = spyOn(Math, 'random').mockImplementation(() => draws.shift() ?? real());
  try {
    const port = await __testInternals__.findPort();
    expect(port).not.toBe(10080);
    expect(random.mock.calls.length).toBeGreaterThanOrEqual(2);
  } finally {
    random.mockRestore();
  }
});
