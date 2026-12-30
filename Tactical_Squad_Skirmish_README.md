# Tactical Squad Skirmish (Working Title)

An open-source, self-hostable, zero-telemetry turn-based tactical skirmish game with fog-of-war, height-based line of sight, shared AP pools, and simple dice-driven combat. Designed web-first with a strict server-authoritative API ready for future native iOS and Android apps.

---

## Core Design Specification

* **Core Loop:** Turn-based skirmish on a square grid. Players build persistent squads using a **point-buy cap** (no per-unit weapon/perk customization in MVP).
* **Action Economy:** **Shared AP pool** per squad per turn. Units spend AP to move, attack, or interact with objectives.
* **Combat (Simple Dice):** Server-side deterministic/audited RNG (e.g., `d6` or `2d6` roll against a target threshold modified by cover/elevation, dealing fixed damage or simple hit/crit). All math is transparent in the combat log.
* **Terrain, Height & Cover:**
  * Square grid with tile elevation levels.
  * Buildings and terrain features block line-of-sight (LOS) based on height and grant **low/full cover** modifiers to adjacent units.
* **Fog of War (Explored Memory):**
  * Visibility is tied strictly to each unit's `sight` stat + LOS raycasting.
  * **Explored memory:** Terrain and buildings stay visible once discovered (dimmed); enemy positions are **stripped by the server** unless currently in LOS (never sent to the client payload).
* **Maps:** Hybrid generation—procedural terrain layout populated with **pre-made stamped prefabs** (buildings, compounds, cover clusters).
* **Objectives & Win Conditions:** Eliminate the enemy squad OR complete the map objective:
  * King of the Hill
  * Extraction / Payload
  * Sabotage
* **Multiplayer Modes:**
  * **Live synchronous:** WebSockets + optional turn timer.
  * **Async turn-based:** Persistent game state, reconnect anytime, optional webhook notification hook for self-hosters.
* **Privacy & Hosting:**
  * **Open-source & self-hostable** (single `docker compose up`).
  * **Zero telemetry/tracking:** No analytics, no third-party cookies, no external CDN fonts/scripts required, minimal local auth.
* **Platform Strategy:** Core web client first, strict API/WebSocket boundary so native iOS/Android apps can plug into the exact same backend later.

---

## Recommended Tech Stack

* **Monorepo:** `pnpm` workspaces
  * `packages/shared`: Pure TypeScript types, Zod schemas, grid/LOS math, map prefab definitions, and API contracts. (Zero DOM/Node dependencies so mobile clients can reuse validation/types.)
  * `apps/server`: Node.js + **Fastify** (REST) + **Socket.IO** or native `ws` (live turns) + **SQLite** (via Drizzle ORM) for zero-config self-hosting.
  * `apps/web`: **React + TypeScript + Vite**, rendering the tactical board via **HTML5 Canvas** (or PixiJS) + Tailwind CSS for HUD and squad builder.
* **Auth:** Local session tokens (HTTP-only cookie for web, Bearer JWT/API token for future iOS/Android clients).
* **Deployment:** Multi-stage `Dockerfile` + `docker-compose.yml` mounting a single SQLite volume.

---

## Core Architecture Rules

1. **Strict Server Authority:** The client sends *intents* (`MOVE_UNIT`, `ATTACK`, `END_TURN`, `INTERACT`). The server validates AP, LOS, range, and turn ownership, rolls dice, updates state, and persists to the database.
2. **Fog-of-War Sanitizer:** Never broadcast raw `GameState` to clients. Every state response and WebSocket event passes through `sanitizeStateForPlayer(gameState, playerId)`, stripping invisible enemy units and unseen dynamic events.
3. **Pure Game Engine:** All rules live in deterministic pure functions inside `apps/server/src/engine/` (taking `state + action + rng` -> `newState + events`).
4. **Data Minimization:** Store only user ID, handle, password hash (Argon2), saved squads, and match state. No IP logging, no user-agent tracking, and no analytics tables.
5. **Async + Live Parity:** Both modes use the exact same REST/command pipeline; live mode simply pushes WebSocket notifications when state updates.

---

## Phased Implementation Plan

### Phase 0: Repo Scaffold & Shared Contracts
* **Goal:** Set up monorepo, Docker skeleton, and shared TypeScript types.
* **Deliverables:**
  * `UnitTemplate`, `Squad`, `Tile`, `MapPrefab`, `GameState`, `PlayerAction`, `GameEvent` schemas (Zod).
  * Shared grid utilities (Manhattan/Chebyshev distance, Bresenham/supercover LOS raycast accounting for height).
* **Verification:** Unit tests verifying LOS blocking behind buildings and across elevation changes.

### Phase 1: Map Generator & Objective Engine
* **Goal:** Hybrid procedural map builder + objective definitions.
* **Deliverables:**
  * JSON-based prefab format for buildings/features (footprint, wall tiles, elevation, cover flags, spawn/objective markers).
  * Procedural map assembler that places prefabs with guaranteed navigable corridors and balanced spawn distances.
  * Objective handlers: `elimination`, `king_of_the_hill`, `extraction`, `sabotage`.
* **Verification:** CLI/test script that generates 50 maps and asserts spawn symmetry, connectivity (flood-fill check), and valid objective placement.

### Phase 2: Headless Game Engine & Fog of War
* **Goal:** Playable match logic with zero UI.
* **Deliverables:**
  * Shared AP pool deduction, movement cost validation, cover calculation.
  * Simple dice combat resolver returning hit/miss/cover breakdown logs.
  * `exploredMemory` bitmask/set per player + `sanitizeStateForPlayer()` filter.
* **Verification:** Comprehensive test suite simulating a full match (live turn flow, hidden enemy moving out of LOS, dice roll resolution, win conditions).

### Phase 3: Backend API, Persistence & Real-Time Layer
* **Goal:** Open-source self-hostable server with zero-telemetry auth.
* **Deliverables:**
  * SQLite + Drizzle migrations (`users`, `squads`, `matches`, `match_events`).
  * Auth endpoints (`/auth/register`, `/auth/login`, `/auth/logout`) supporting both cookies and Bearer tokens.
  * Squad Builder CRUD endpoints with server-side point-buy validation.
  * Match endpoints: create/join, submit action (works for async), fetch sanitized state, plus WebSocket room broadcast for live games.
  * `Dockerfile` + `docker-compose.yml`.
* **Verification:** Integration test confirming Player A cannot inspect Player B's hidden unit coordinates via REST or WebSocket payloads.

### Phase 4: Core Web Client (MVP)
* **Goal:** Playable browser UI covering squad building, match lobby, and tactical board.
* **Deliverables:**
  * Auth & lobby screen (create live vs. async match, join via code, view active async turns).
  * **Squad Builder:** Browse unit templates, enforce point-buy cap, save persistent squads.
  * **Tactical Board:** Canvas/grid renderer with pan/zoom, tile elevation shading, cover icons, fog-of-war dimming (explored vs. active sight), AP bar, dice roll combat log, and objective indicators.
  * Reconnection handling and "your turn" indicator for async matches.
* **Verification:** End-to-end playtest in two browser windows confirming fog-of-war, LOS blocking, dice rolls, and win conditions.

### Phase 5: Hardening & Mobile-Readiness
* **Goal:** Prep for public self-hosting and future iOS/Android clients.
* **Deliverables:**
  * OpenAPI spec auto-generated from Fastify/Zod routes so native apps can generate typed clients.
  * Webhook hook (`TURN_NOTIFY_URL`) so self-hosters can wire up Discord/ntfy/push notifications for async turns without collecting user emails.
  * Updated self-hosting guide, privacy statement, and contributing docs.

---

## Kickoff Prompt for Claude Code

Once you initialize an empty directory with this `README.md`, run:

> Read `README.md`. Start with **Phase 0**: scaffold a `pnpm` TypeScript monorepo with `packages/shared`, `apps/server`, and `apps/web`. Define the Zod schemas for units, squads, tiles (with elevation/cover), map prefabs, and game actions. Implement the square-grid LOS raycast utility that respects height and blocking tiles, and write Vitest unit tests covering buildings blocking sightlines. Do not add any telemetry, analytics, or external CDN dependencies.

---

## Self-Hosting (Planned)

```bash
# Clone the repository and start the server + web client
docker compose up -d
```

## Privacy Guarantee

This software is designed to collect zero user telemetry. No analytics, tracking scripts, IP logs, or third-party external dependencies are included. All data remains strictly on the host machine's SQLite volume.