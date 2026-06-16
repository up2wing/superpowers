# Superpowers for CodeBuddy IDE

Complete guide for using Superpowers with [CodeBuddy IDE](https://www.codebuddy.cn/).

CodeBuddy IDE is Tencent Cloud's AI-native IDE. It supports the same skills/hooks model as Claude Code, with project-level (`.codebuddy/`) and user-level (`~/.codebuddy/`) configuration directories.

## Installation

Superpowers integrates with CodeBuddy IDE via two of CodeBuddy's first-class extension points: its **skills** system (`use_skill` tool, auto-discovered from `skills/` directories) and its **SessionStart hooks** (declared in `settings.json`). There is no marketplace plugin install command yet, so installation is done by pointing CodeBuddy at a clone of this repository.

### Prerequisites

- CodeBuddy IDE installed: <https://www.codebuddy.cn/>
- Git available on `PATH`
- Bash available (Git Bash on Windows is fine — Superpowers uses a polyglot wrapper)

### Step 1 — Clone the repository

```bash
git clone https://github.com/obra/superpowers.git ~/superpowers
```

You can clone anywhere; just remember the path.

### Step 2 — Pick an install scope

CodeBuddy reads `settings.json` from two locations:

- **Project-level** (`<workspace>/.codebuddy/settings.json`) — only active when you open that workspace.
- **User-level** (`~/.codebuddy/settings.json`) — active in every workspace you open.

For most users, **user-level** is what you want. Project-level is useful if you only want Superpowers in specific projects.

### Step 3 — Register the SessionStart hook

#### User-level install (recommended)

Open or create `~/.codebuddy/settings.json` and merge in the `hooks.SessionStart` entry below, replacing `~/superpowers` with your actual checkout path:

```json
{
  "hooks": {
    "SessionStart": [
      {
        "matcher": "startup",
        "hooks": [
          {
            "type": "command",
            "command": "/absolute/path/to/superpowers/hooks/run-hook.cmd session-start",
            "timeout": 30
          }
        ]
      }
    ]
  }
}
```

A reference template lives at `.codebuddy-plugin/settings.json` in this repo — copy the `hooks` block from there and replace the `SUPERPOWERS_REPO_PATH` placeholder with your real path. CodeBuddy supports `$VAR` expansion in the `command` field, so `$HOME/superpowers/hooks/run-hook.cmd session-start` also works.

If you already have other hooks in `settings.json`, merge the `SessionStart` array instead of overwriting the file.

#### Project-level install (optional)

To activate Superpowers in a specific workspace only, copy `.codebuddy/settings.json` from this repo to your project's `.codebuddy/settings.json`. The shipped file uses `$CODEBUDDY_PROJECT_DIR/hooks/run-hook.cmd session-start`, which expects the superpowers checkout to *be* the workspace — useful when you're hacking on Superpowers itself, but not what you want for using Superpowers in your own project.

For a project-level install pointing at an external superpowers checkout, use an absolute path the same way as the user-level install:

```json
{
  "hooks": {
    "SessionStart": [
      {
        "matcher": "startup",
        "hooks": [
          {
            "type": "command",
            "command": "/absolute/path/to/superpowers/hooks/run-hook.cmd session-start",
            "timeout": 30
          }
        ]
      }
    ]
  }
}
```

Project-level hooks override user-level hooks when both are configured.

### Step 4 — Restart CodeBuddy

CodeBuddy applies hook config to new sessions only. Open a new chat session — the existing one will not see the change.

### Step 5 — Verify

In a fresh session, ask:

> What are your superpowers?

The model should respond by describing the Superpowers skills system. If it has no idea what you're talking about, the bootstrap didn't load — see [Troubleshooting](#troubleshooting).

For the full acceptance test, send exactly:

> Let's make a react todo list

A working install triggers `brainstorming` before any code is written.

### Acceptance test transcript

Recorded against CodeBuddy IDE on 2026-06-16, in a fresh session opened in a workspace **outside** this repo (so only the user-level `~/.codebuddy/settings.json` and `~/.codebuddy/skills/` symlinks were active — no project-level overrides).

**User:** `What are your superpowers?`

**Agent:** Loaded `using-superpowers` via `use_skill`, then enumerated the available skills (brainstorming, systematic-debugging, test-driven-development, writing-plans, code review, git workflows, Monorepo, SQL, error handling, auth, E2E testing, document tools, etc.) along with the skill-priority rules. Confirmed the bootstrap was injected and `use_skill` resolves Superpowers skills.

**User:** `Let's make a react todo list`

**Agent:**
```
UseSkill: brainstorming
执行成功

Using brainstorming skill to design your React Todo List.

让我先了解一下项目上下文：

[reads project root, finds empty directory]

项目是空目录，我们从零开始。

第一个问题：

这个 Todo List 的主要使用场景是什么？

1. 学习/演示目的 - 简单的 CRUD，展示 React 基础概念
2. 个人日常工具 - 需要持久化（localStorage 或后端），更实用的功能
3. 其他 - 你有特定需求

这会影响复杂度和技术选型。
```

The agent auto-triggered `brainstorming` before writing any code, then opened with a Socratic clarifying question — exactly the behavior the porting guide requires.

## How It Works

```mermaid
%%{init: {'theme':'dark'}}%%
flowchart LR
    A[CodeBuddy starts a session] --> B[Reads settings.json hooks]
    B --> C[Runs run-hook.cmd session-start<br/>matcher=startup]
    C --> D[hooks/session-start detects<br/>CODEBUDDY_PROJECT_DIR]
    D --> E[Emits hookSpecificOutput.additionalContext<br/>with using-superpowers SKILL.md inlined]
    E --> F[CodeBuddy injects content into<br/>system prompt]
    F --> G[CodeBuddy auto-discovers skills/<br/>and surfaces SKILL.md frontmatter]
    G --> H[Agent sees bootstrap +<br/>available skill descriptions]
    H --> I[On user message, agent calls<br/>use_skill: brainstorming etc.]
```

The integration ships three files:

- **`.codebuddy-plugin/plugin.json`** — package metadata used for version tracking and (eventually) marketplace registration. Mirrors the `.claude-plugin/plugin.json` and `.kimi-plugin/plugin.json` shape.
- **`.codebuddy-plugin/settings.json`** — user-level hook template with a `SUPERPOWERS_REPO_PATH` placeholder, intended to be merged into `~/.codebuddy/settings.json`.
- **`.codebuddy/settings.json`** — project-level hook config that activates Superpowers when this repo is itself opened as a workspace in CodeBuddy.

When CodeBuddy fires the `SessionStart` hook, it executes `hooks/run-hook.cmd session-start`. The polyglot wrapper locates `bash` and dispatches to `hooks/session-start`, which reads `skills/using-superpowers/SKILL.md`, wraps it in `<EXTREMELY_IMPORTANT>` tags, and emits the JSON shape CodeBuddy expects (`{"continue": true, "hookSpecificOutput": {"hookEventName": "SessionStart", "additionalContext": "..."}}`). CodeBuddy injects that context into the model's system prompt for the session.

The bootstrap teaches the model to call `use_skill` whenever a skill might apply. The full tool mapping for CodeBuddy lives in [`skills/using-superpowers/references/codebuddy-tools.md`](../skills/using-superpowers/references/codebuddy-tools.md) — the model reads it on demand when it needs concrete tool names.

## Personal Skills

Create your own skills under `~/.codebuddy/skills/<skill-name>/SKILL.md`. CodeBuddy auto-discovers user-level skills from this directory and surfaces them alongside the bundled Superpowers skills.

Project-specific skills go in `<workspace>/.codebuddy/skills/<skill-name>/SKILL.md`. Project skills override user skills when names collide.

## Updating

```bash
cd ~/superpowers   # or wherever you cloned it
git pull
```

Then start a new CodeBuddy session — the bootstrap reloads `SKILL.md` on every session start, so the latest content is always picked up.

## Troubleshooting

### "What are your superpowers?" gets a confused answer

The hook didn't run, or its output didn't make it into the system prompt. Check:

1. The `command` path in `settings.json` is absolute and points at the actual `hooks/run-hook.cmd` in your clone.
2. The hook script is executable: `ls -l ~/superpowers/hooks/session-start` should show executable permissions.
3. Run the hook manually to confirm it produces JSON:
   ```bash
   CODEBUDDY_PROJECT_DIR=~/superpowers ~/superpowers/hooks/run-hook.cmd session-start | head -c 300
   ```
   You should see `{"continue":true,"hookSpecificOutput":{...}}`.
4. Did you start a fresh session? CodeBuddy doesn't re-apply hooks to existing sessions.

### `bash: command not found` (Windows)

CodeBuddy on Windows needs Git Bash or an MSYS2 `bash` on `PATH`. Install Git for Windows or add an existing bash to `PATH`. The polyglot wrapper at `hooks/run-hook.cmd` searches standard Git for Windows install locations automatically, but it can't find a bash that isn't installed.

### Skills don't trigger after the bootstrap loads

1. Confirm the model knows it has superpowers (Verify step above).
2. Try the acceptance prompt: `Let's make a react todo list`. A working install loads `brainstorming` before writing code. If the model just dives in, your bootstrap may be loading but skill discovery isn't seeing the `skills/` directory.
3. Make sure the skills directory is readable from CodeBuddy's process — symlinks across drives or permission boundaries can confuse it.

### Hook fires but timeout warnings appear

Increase the `timeout` value in `settings.json`. The default 30 seconds is generous, but cold disks or network mounts can be slower. CodeBuddy treats hook timeout failures as non-fatal — the session still starts, just without Superpowers.

## Limitations

- **No native plugin install command.** CodeBuddy does not yet expose a marketplace `install` command equivalent to Claude Code's `/plugin install`. Until it does, users have to merge the hook config into `settings.json` manually. This is a documented limitation, not a workaround — the [Superpowers porting guide](porting-to-a-new-harness.md) explicitly says ports must not silently hand-edit user config.
- **No native todo tool.** CodeBuddy's `task` is a subagent dispatcher, not a `TodoWrite` analogue. Skills that ask the agent to "create a todo" fall back to maintaining a plan file under `.codebuddy/plans/` or a top-level `TODO.md`. See `references/codebuddy-tools.md` for the full mapping.

## Getting Help

- Report Superpowers issues: <https://github.com/obra/superpowers/issues>
- Main Superpowers docs: <https://github.com/obra/superpowers>
- CodeBuddy IDE docs: <https://www.codebuddy.cn/docs/ide/Introduction>
- CodeBuddy hooks reference: <https://www.codebuddy.cn/docs/ide/Features/Hooks>
- CodeBuddy skills reference: <https://www.codebuddy.cn/docs/ide/Features/Skills>
