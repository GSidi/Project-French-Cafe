---
# ── Identity ──────────────────────────────────────────────── (ADO field)
id: 001
type: Story
title: List venues with a single query
parent: null

# ── Planning ──────────────────────────────────────────────────
state: New
priority: 2
story_points: 2
severity: null
tags: [backend, venues, performance, sqlalchemy]

# ── Execution (filled in by the pipeline) ────────────────────
assigned_to: null
branch: null
pr: null
---

# 001 · List venues with a single query

## Description

As a customer opening the app, I want the venue list to load with one database round trip,
so that the list stays fast no matter how many venues exist.

Today `list_venues` in `backend/app/venues/service.py` is the deliberate naive version: 1 query
for the venues plus 2 count queries per venue (1 + 2N — 9 SELECTs for the 4 seeded venues).
Rewrite it as a single `LEFT JOIN` + `GROUP BY` query. The response shape (`VenueSummary`) and the
endpoint (`GET /venues`) do not change — this is a pure internal rewrite.

Target SQL (agreed design — translate this to SQLAlchemy Core-style `select(...)`):

```sql
SELECT venues.id, venues.name, venues.address,
       COUNT(tables.id) AS total_tables,
       COUNT(tables.id) FILTER (WHERE tables.status = 'FREE') AS free_tables
FROM venues
LEFT JOIN tables ON tables.venue_id = venues.id AND tables.is_active = true
WHERE venues.is_active = true
GROUP BY venues.id
```

## Acceptance Criteria

- [ ] **AC1** — Given the seed data, when `GET /venues` is called, then the response contains exactly
      4 venues with (free/total): **Bricks 2/5, Grasshopper 6/6, Maya 3/6, Buddies 0/0**, and each
      item has the same fields as today (`id`, `name`, `address`, `free_tables`, `total_tables`).
      Verify: from `backend/` run `.venv\Scripts\python -m scripts.seed`, then
      `Invoke-RestMethod http://127.0.0.1:8000/venues` and compare counts per venue name.
- [ ] **AC2** — Given the server is running, when `GET /venues` is called once, then exactly **1**
      `SELECT` against `venues`/`tables` appears in `.claude/dev-server.log` for that request
      (between its `BEGIN (implicit)` and `ROLLBACK`).
      Verify: read the tail of `.claude/dev-server.log` after a single request.
- [ ] **AC3** — Buddies (a venue with zero tables) is still returned with `0/0`, proving the join is a
      `LEFT JOIN` and the `tables.is_active` filter is in the `ON` clause, not the `WHERE`.
      Verify: covered by AC1's Buddies row; also inspect the logged SQL for `LEFT OUTER JOIN ... ON ... AND tables.is_active`.
- [ ] **AC4** — Bricks' inactive FREE table (T5) is not counted in either number.
      Verify: Bricks reads 2/5, not 3/6.

## Tasks

- [ ] Rewrite `list_venues` as one `select(...)` using `func.count(Table.id)`,
      `func.count(Table.id).filter(Table.status == TableStatus.FREE)`, `.label(...)`,
      `.outerjoin(Table, and_(...))`, `.where(Venue.is_active ...)`, `.group_by(Venue.id)`.
- [ ] Execute with `db.execute(stmt).all()` and map each row to `VenueSummary`.
- [ ] Keep the docstring; update it to say it is a single query.
- [ ] Verify AC1–AC4 and record the results in the Log.

## Scope

- **In scope:** `backend/app/venues/service.py` (`list_venues` only).
- **Out of scope:** `schemas.py`, `router.py`, `models.py`, migrations, seed script, any other
  endpoint. No new dependencies.

## Notes / Constraints

- Select **columns**, not whole ORM objects (`select(Venue.id, Venue.name, ...)`).
- Compare against the enum `TableStatus.FREE`, never the string `"FREE"`.
- The dev server is managed by hooks (see `CLAUDE.md`) — do not start/stop it by hand; it reloads on save.
- Seed data facts: 4 venues, 18 tables; Buddies has zero tables; Bricks T5 is an inactive FREE table.
- Response order is not part of the contract for this story.

## Log

- 2026-11-30 · George + Claude · Story written (pilot for the agent pipeline).
