import { useEffect, useState } from 'react';

type ServerStatus = 'checking' | 'online' | 'offline';

/** Placeholder until the lobby and board arrive in Phase 4. */
export function App() {
  const [status, setStatus] = useState<ServerStatus>('checking');

  useEffect(() => {
    const controller = new AbortController();
    fetch('/api/health', { signal: controller.signal })
      .then((response) => setStatus(response.ok ? 'online' : 'offline'))
      .catch(() => {
        if (!controller.signal.aborted) setStatus('offline');
      });
    return () => controller.abort();
  }, []);

  return (
    <main className="grid min-h-screen place-content-center gap-2 bg-stone-900 text-center text-stone-100">
      <h1 className="text-3xl font-semibold">Tactical Squad Skirmish</h1>
      <p className="text-stone-400">Server: {status}</p>
    </main>
  );
}
