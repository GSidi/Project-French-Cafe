---
# ── Identity ──────────────────────────────────────────────── (ADO field)
id: NNN
type: Story                 # Story | Bug | Task
title: <short title>
parent: null

# ── Planning ──────────────────────────────────────────────────
state: New                  # New | Active | Resolved | Closed
priority: 2                 # 1 (highest) – 4
story_points: null
severity: null              # Bugs only
tags: []

# ── Execution (filled in by the pipeline) ────────────────────
assigned_to: null
branch: null
pr: null
---

# NNN · <title>

## Description

As a <who>, I want <what>, so that <why>.

<Current state and the intended change.>

## Acceptance Criteria

- [ ] **AC1** — Given <context>, when <action>, then <expected result>.
      Verify: <exact command or check>.

## Tasks

- [ ] <implementation step>
- [ ] Verify all ACs and record the results in the Log.

## Scope

- **In scope:** <files / functions this item may change>
- **Out of scope:** <files and areas not to touch>

## Notes / Constraints

- <hints, conventions, relevant rules from docs/BUSINESS_RULES.md>

## Log

- YYYY-MM-DD · <who> · Story written.
