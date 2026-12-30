import { expect, it } from 'vitest';
import { buildApp } from '../src/app.ts';

it('reports health', async () => {
  const app = await buildApp();
  const response = await app.inject('/api/health');
  expect(response.statusCode).toBe(200);
  expect(response.json()).toEqual({ status: 'ok' });
});

it('never logs the client address or user agent', async () => {
  const lines: string[] = [];
  const app = await buildApp({ logStream: { write: (line) => void lines.push(line) } });
  await app.inject({
    url: '/api/health',
    remoteAddress: '203.0.113.7',
    headers: { 'user-agent': 'secret-browser' },
  });
  const log = lines.join('');
  expect(log).toContain('/api/health');
  expect(log).not.toContain('203.0.113.7');
  expect(log).not.toContain('secret-browser');
});
