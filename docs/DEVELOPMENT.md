# Development

The design and the phase plan are in `Tactical_Squad_Skirmish_README.md`. Phase 0 is complete.

## Commands

Needs Node 24 or later. If pnpm is not installed, write `npx pnpm@12.31.0` in place of `pnpm`.

```bash
pnpm install
pnpm dev        # web on http://localhost:5173, API on http://127.0.0.1:3000
pnpm test
pnpm typecheck
pnpm build
```

Node runs the server's TypeScript directly, so the server has no build step.

## Docker

On the Docker host: `docker compose up -d`. Set `SKIRMISH_PORT` to change the port from 3000.

To build and run on another machine over SSH:

```bash
scripts/deploy.sh user@host /absolute/remote/directory 3000
```

The script deletes files in the remote directory that are not in this project.

## Rules decided in Phase 0

- Heights are in levels. Ground elevation is a whole number; an obstacle adds steps of 0.5.
- Units look from 0.75 levels above their ground, so they see over a half-height wall but not over a full one.
- Line of sight is symmetric: if A sees B, then B sees A.
- Units can look past one corner, but not between two walls that touch diagonally.
- Units do not block line of sight.
- Sight range counts a diagonal step as one tile.
- Clients receive a `PlayerView`, never a `GameState`. The two shapes differ so that a raw state fails validation.
