# Agents & Skills — Study Guide

> Reference for designing Claude Code **subagents** and **skills**, written while building the
> cafeteria project's AI dev team. Field lists checked against the official docs on 2026-11-30
> (`code.claude.com/docs/en/sub-agents` and `/skills`) — features move fast, so re-check the docs
> when something doesn't behave as written here.

---

## 1. The mental model

An LLM agent is **a model + a context window + a set of tools + instructions**. Every Claude Code
customisation is just a different way of controlling one of those four things:

| You want to control…            | Use            | Lives in                                 |
|---------------------------------|----------------|------------------------------------------|
| What is *always* known          | `CLAUDE.md`    | repo root (project) / `~/.claude/` (you) |
| *How* to do a recurring job     | **Skill**      | `.claude/skills/<name>/SKILL.md`         |
| *Who* does a job, in isolation  | **Subagent**   | `.claude/agents/<name>.md`               |
| What *must* happen, guaranteed  | **Hook**       | `.claude/settings.json`                  |
| What external systems exist     | MCP server     | settings / `.mcp.json`                   |

Rules of thumb:

- **CLAUDE.md = facts. Skill = procedure. Subagent = worker. Hook = enforcement.**
- Instructions (CLAUDE.md, skills, agent prompts) are *advice the model usually follows*.
  Hooks are *code the harness always runs*. If "usually" isn't good enough, it's a hook.
- The **context window is the scarce resource.** Almost every design decision below is really a
  decision about what gets loaded into context, when, and for how long.

---

## 2. Skills

### 2.1 What a skill is

A folder with a `SKILL.md` (frontmatter + markdown instructions), optionally plus supporting files.
It is a **reusable procedure or body of knowledge** that loads *on demand*.

```
.claude/skills/
└── db-migrations/
    ├── SKILL.md            ← required: frontmatter + instructions
    ├── reference.md        ← optional: deep detail, loaded only if SKILL.md points to it and it's needed
    ├── examples.md         ← optional
    └── scripts/check.py    ← optional: executed, not read into context
```

Real-world example already on your disk: FastAPI ships one —
`backend/.venv/Lib/site-packages/fastapi/.agents/skills/fastapi/SKILL.md`, with a `references/`
folder. Read it: short SKILL.md as an index, details pushed into reference files.

### 2.2 Progressive disclosure (the key idea)

Three levels, each loaded only when needed:

1. **Listing** — `name` + `description` of every skill is *always* in context (small budget).
2. **Body** — the full `SKILL.md` loads when the skill is invoked, and stays for the session.
3. **Supporting files** — loaded only when the body references them *and* the task needs them.

Consequence: you can have 50 skills installed and pay almost nothing for the 48 you're not using.
That's why stack knowledge (DB, React…) is cheaper as skills than as separate agents.

### 2.3 Frontmatter fields

| Field                       | Meaning                                                                      |
|-----------------------------|------------------------------------------------------------------------------|
| `name`                      | The `/command` name. Defaults to the folder name.                             |
| `description`               | What it does + when to use it. **The routing signal.** Key use case first.  |
| `when_to_use`               | Extra trigger text appended to description (combined cap ~1,536 chars).      |
| `argument-hint`             | Autocomplete hint, e.g. `[story-file]`.                                       |
| `arguments`                 | Named positional args, usable as `$name`.                                     |
| `disable-model-invocation`  | `true` → only *you* can run it (`/name`); Claude never auto-triggers it.      |
| `user-invocable`            | `false` → hidden from `/` menu; only Claude uses it (background knowledge).   |
| `allowed-tools`             | Tools pre-approved (no prompt) while the skill runs. Does *not* restrict.    |
| `disallowed-tools`          | Tools removed while the skill is active. *This* is the restricting one.      |
| `model`, `effort`           | Override model / reasoning effort for that turn.                             |
| `context: fork`             | Run the skill inside a forked **subagent** instead of the main conversation.  |
| `agent`                     | Which subagent type to fork into (with `context: fork`).                     |
| `paths`                     | Glob patterns — skill only activates for matching files.                     |
| `hooks`                     | Hooks active once the skill has been invoked.                                |
| `shell`                     | `bash` (default) or `powershell` for injected commands.                      |

Invocation matrix:

| Setting                          | You can `/run` | Claude auto-uses | Description in context |
|----------------------------------|:--------------:|:----------------:|:----------------------:|
| default                          | ✅             | ✅               | ✅                     |
| `disable-model-invocation: true` | ✅             | ❌               | ❌                     |
| `user-invocable: false`          | ❌             | ✅               | ✅                     |

**When to use which:** anything with side effects you want to trigger deliberately (deploy, commit,
"run the pipeline") → `disable-model-invocation: true`. Pure knowledge (conventions, gotchas) →
default or `user-invocable: false`.

### 2.4 Arguments and dynamic context

- `$ARGUMENTS` — everything typed after `/name`.
- `$0`, `$1` … (or `$ARGUMENTS[0]`) — positional, **0-based**.
- `${CLAUDE_SKILL_DIR}` — path to the skill's own folder (for referencing its scripts/templates).
- `${CLAUDE_PROJECT_DIR}` — project root.
- `` !`git branch --show-current` `` — runs the command **before** Claude reads the skill and pastes
  the output in. Use it to inject live state (current branch, git status) so the model doesn't
  spend a tool call finding it. A non-zero exit aborts the skill unless you add `|| true`.
  On this Windows machine, set `shell: powershell` if the command is PowerShell.

### 2.5 Writing a good skill body

- **Imperative, numbered steps** for procedures. The model follows a checklist far better than prose.
- **State the done-condition.** "You are finished when X, Y, Z are true."
- **Say what NOT to do** when there's a known trap ("never run `alembic` from the repo root").
- **Keep SKILL.md short**; push long reference material into supporting files and link to them.
- **Don't restate what the model already knows** (how Python works). Spend words only on what's
  specific to *this* job or *this* codebase.

---

## 3. Subagents

### 3.1 What a subagent is

A separate Claude instance with **its own fresh context window**, its own **system prompt** (the
markdown body), its own **tool list**, optionally its own model. The parent sends it a task; it
works; it returns **only its final report** to the parent.

```
Main conversation ──task──► Subagent (clean context, own tools)
        ▲                         │ reads 40 files, runs tests…
        └────── final report ─────┘   (all of that stays out of the parent's context)
```

That's the whole value proposition, and the whole cost:

| Benefit                                   | Cost                                              |
|-------------------------------------------|---------------------------------------------------|
| Parent context stays small                | Starts cold — must re-read what it needs          |
| Independent "fresh eyes" (great for review) | Only a summary comes back — detail can be lost  |
| Scoped tools/permissions per role          | Can't ask *you* questions mid-task                |
| Can run in parallel / background           | Each one costs its own tokens                     |

### 3.2 File locations & precedence (highest wins on name clash)

1. Managed/organisation settings
2. `--agents` CLI flag (session only)
3. `.claude/agents/` — **project** (check into git)
4. `~/.claude/agents/` — **user**, all your projects
5. Plugin `agents/` folders

### 3.3 Frontmatter fields

| Field              | Meaning                                                                          |
|--------------------|----------------------------------------------------------------------------------|
| `name` *(req.)*    | Unique id. No `:`, can't start with `-`.                                         |
| `description` *(req.)* | **When Claude should delegate to it.** The routing signal.                   |
| `tools`            | Allow-list. **Omit = inherits all tools.** Prefer explicit.                       |
| `disallowedTools`  | Deny-list applied on top. (Note camelCase here vs kebab-case in skills!)         |
| `model`            | `sonnet` / `opus` / `haiku` / `fable` / full id / `inherit`.                      |
| `effort`           | `low` … `max`.                                                                   |
| `permissionMode`   | e.g. `default`, `acceptEdits`, `plan`. Be conservative.                          |
| `maxTurns`         | Hard stop on how long it can run.                                                |
| `skills`           | Skills **preloaded** in full at start (it can still invoke others).              |
| `isolation: worktree` | Runs in its own temporary git worktree — safe parallel work.                  |
| `memory`           | Give it persistent memory (`user` / `project` / `local`).                         |
| `background`       | `true` → always runs in background.                                              |
| `hooks`, `mcpServers` | Scoped to this agent.                                                         |
| `color`            | UI colour, so you can tell agents apart in the transcript.                       |

Files are **silently skipped** if: `---` isn't line 1, `name` or `description` is missing, or the
YAML doesn't parse. Unknown fields are silently ignored — so a typo like `disallowed-tools` on an
agent does nothing and tells you nothing. If an agent "doesn't exist", check the YAML first.

### 3.4 How agents get invoked

- **Automatically** — Claude matches the task against every agent's `description`.
  Phrases like "Use proactively after code changes" push it to delegate more eagerly.
- **By name** — "use the reviewer agent to…", or `@agent-reviewer`.
- **As the whole session** — `claude --agent reviewer`.
- **From a skill** — a skill's steps say "delegate to the X agent", or `context: fork` + `agent: X`.
- **Nesting** — subagents *can* spawn subagents (up to 3 levels by default). Block it by leaving
  `Agent` out of `tools`. For a pipeline, keep orchestration in one place (a skill) rather than
  letting agents chain each other — it's easier to reason about and debug.

### 3.5 Writing a good agent prompt (the body)

A strong agent system prompt has these sections:

1. **Role & mission** — one or two sentences. "You are a code reviewer. Your job is to find defects
   before a human reviews the PR — not to fix them."
2. **Inputs** — what it will be given and where to look (story file, `CLAUDE.md`, rules docs).
3. **Process** — numbered steps.
4. **Standards / rules** — the non-negotiables.
5. **Boundaries** — what it must never do (merge, push to main, edit migrations already applied…).
6. **Output contract** — the *exact* shape of its final report. The parent only sees this, so
   design it for the reader: verdict first, then findings with `file:line`, then anything uncertain.

The output contract is the most commonly forgotten part, and the one that makes agents composable:
if the reviewer always ends with `VERDICT: APPROVE | CHANGES_REQUESTED`, an orchestrator skill can
branch on it.

---

## 4. Combining them — patterns

| Pattern                         | How                                                    | Use when                                   |
|---------------------------------|--------------------------------------------------------|--------------------------------------------|
| **Skill as orchestrator**       | Skill steps: "delegate to A, then B, loop if…"         | A pipeline you trigger (`/implement-story`) |
| **Agent + preloaded skills**    | Agent frontmatter `skills: [db-migrations]`            | The agent *always* needs that knowledge    |
| **Agent + on-demand skills**    | Agent just has the Skill tool; descriptions route it   | Knowledge needed only for some tasks       |
| **Forked skill**                | Skill frontmatter `context: fork`, `agent: reviewer`   | A one-shot job that shouldn't pollute your context |
| **Interactive skill**           | Plain skill in main conversation                       | Needs back-and-forth with you (refinement) |

**Generic vs specific — the reusability rule:**

> Behaviour goes in the agent/skill. Project knowledge goes in project files.

The reviewer prompt says *"check against the project's `docs/BUSINESS_RULES.md`"* — it does **not**
contain the cafeteria's rules. Same agent, any project. Develop in `.claude/` (project), promote to
`~/.claude/` (user) once stable, package as a **plugin** to share with others or across machines.

---

## 5. Design checklist (use for every new agent/skill)

1. **Does this need to exist?** Could a line in `CLAUDE.md` do it? Could an existing one be extended?
2. **Skill or agent?** Needs isolation / fresh eyes / different tools → agent. Needs to talk to you
   or is just a procedure/knowledge → skill.
3. **Description** — would a stranger know *exactly* when to use it from that one line?
4. **Tools** — least privilege. A reviewer has no `Edit`/`Write`.
5. **Boundaries** — the "never" list.
6. **Done-condition / output contract** — how does it know it's finished, and what does it return?
7. **Generic?** — any project-specific fact in here that belongs in a project file instead?
8. **Test it** — run it on a real, small task. Read the transcript, not just the result.

## 6. Anti-patterns

- **Org-chart agents** — one agent per human job title, regardless of whether the split buys
  isolation, tools or fresh eyes. Every handoff loses context and costs tokens.
- **Vague descriptions** ("helps with code") — never triggered, or triggered for everything.
- **Omitting `tools`** on a role that should be restricted — it silently inherits everything.
- **Giant prompts** — a 600-line agent prompt is mostly ignored. Push reference into skills/files.
- **No exit condition on loops** — dev ↔ reviewer ping-pong forever. Cap the rounds.
- **Trusting the summary** — a subagent saying "all tests pass" is a claim. The orchestrator (or
  you) should see evidence: test output, the log line, the diff.

## 7. Iterating

- Change one thing at a time, re-run the same story, compare.
- When an agent misbehaves, ask: was the instruction **missing**, **ambiguous**, or **buried**?
  Fix that specific cause — don't just add a louder copy of the same instruction.
- Keep a short changelog at the bottom of each agent/skill file — it becomes the "why" record.

## 8. The architect's angle

Designing an agent team is ordinary system design with unusual components:

- **Components** = agents/skills. **Interfaces** = story files and output contracts.
- **Coupling** — agents that depend on each other's prose are tightly coupled; agents that exchange
  a fixed format (frontmatter, `VERDICT:` lines) are loosely coupled.
- **Least privilege, fail-safe defaults, human in the loop for irreversible actions** (merge, deploy).
- **Observability** — transcripts and PR history are your logs. Read them.
- **Cost** — tokens are the runtime cost; context design is the performance tuning.

---

## Self-check questions

1. Why is a 50-skill library cheap but a 50-agent library expensive to *use*?
2. A reviewer agent's frontmatter has no `tools:` line. What can it do, and why is that a problem?
3. When should `/implement-story` have `disable-model-invocation: true`?
4. Story refinement needs to ask you "is this a bug or a task?" — skill or agent, and why?
5. The developer agent reports "all acceptance criteria verified". What should the orchestrator do
   before trusting that?
6. Where do the cafeteria's business rules live, and why not inside the reviewer's prompt?

## Notes

<!-- George's notes -->
