import { resolve } from 'node:path';
import { buildApp } from './app.ts';

const { HOST = '127.0.0.1', PORT = '3000', WEB_ROOT } = process.env;

const app = await buildApp({
  webRoot: WEB_ROOT ? resolve(WEB_ROOT) : undefined,
  logStream: process.stdout,
});

for (const signal of ['SIGINT', 'SIGTERM'] as const) {
  process.once(signal, () => void app.close());
}

await app.listen({ host: HOST, port: Number(PORT) });
