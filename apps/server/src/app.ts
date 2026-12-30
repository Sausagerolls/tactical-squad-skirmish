import fastifyStatic from '@fastify/static';
import Fastify, { type FastifyInstance } from 'fastify';

export interface AppOptions {
  /** Absolute path of the built web client. Leave out to serve the API only. */
  webRoot?: string | undefined;
  /** Receives log lines. Leave out to turn logging off. */
  logStream?: { write(line: string): void } | undefined;
}

export async function buildApp({ webRoot, logStream }: AppOptions = {}): Promise<FastifyInstance> {
  const app = Fastify({
    logger: logStream
      ? {
          level: 'info',
          stream: logStream,
          serializers: {
            // Privacy: Fastify's default also logs the client's IP address and port.
            req: (req) => ({ method: req.method, url: req.url }),
          },
        }
      : false,
  });

  app.get('/api/health', async () => ({ status: 'ok' }));

  if (webRoot) await app.register(fastifyStatic, { root: webRoot });

  return app;
}
