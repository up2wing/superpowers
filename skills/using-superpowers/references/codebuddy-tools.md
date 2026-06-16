# CodeBuddy IDE Tool Mapping

Skills speak in actions ("dispatch a subagent", "create a todo", "read a file"). On CodeBuddy IDE these resolve to the tools below.

## Tools

| Action skills request | CodeBuddy tool |
|----------------------|----------------|
| Read a file | `read_file` |
| Create a new file | `write_to_file` |
| Edit a file | `replace_in_file` |
| Delete a file | `delete_file` |
| Run a shell command | `execute_command` |
| Search file contents | `search_content` (ripgrep-backed) |
| Find files by name | `search_file` |
| Semantic codebase search | `codebase_search` |
| List a directory | `list_dir` |
| Read linter diagnostics | `read_lints` |
| Fetch a URL | `web_fetch` |
| Search the web | `web_search` |
| Invoke a skill | `use_skill` (CodeBuddy's native skill loader) |
| Dispatch a subagent (`Subagent (general-purpose):` template) | `task` with `subagent_name: "code-explorer"` for read-only exploration; for write work, dispatch a team member via `task` with the `name` parameter |
| Multiple parallel dispatches | Multiple `task` calls in one response |
| Task tracking ("create a todo", "mark complete") | CodeBuddy has no `TodoWrite` equivalent — track tasks in a plan file (`.codebuddy/plans/<task>.md`) or a top-level `TODO.md`, and update it with `replace_in_file` as work progresses |
| Ask the user a clarifying question | `ask_followup_question` (use sparingly per the skill rules) |
| Persist long-lived facts | `update_memory` |

## Instructions file

When a skill mentions "your instructions file", on CodeBuddy this is **`CODEBUDDY.md`** at the project root. CodeBuddy reads it automatically and injects the full content into the session context.

For backwards compatibility, CodeBuddy will load `AGENTS.md` if `CODEBUDDY.md` is absent. If you maintain `AGENTS.md` for other agents, you can rely on that fallback or create `CODEBUDDY.md` directly — both are loaded verbatim.

CodeBuddy also supports a multi-tier rule system under `.codebuddy/rules/<rule-name>/RULE.mdc`, with three application types:

- `alwaysApply: true` — always loaded into context (use for core conventions only)
- agent-requested — only the rule's name and description are loaded; the model reads the body when relevant
- manual — only loaded when the user types `@<rule-name>`

User-level rules live at `~/.codebuddy/rules/`.

## Personal skills directory

User-level skills live at **`~/.codebuddy/skills/`** (shared with the CodeBuddy Code CLI). Each skill is a subdirectory containing a `SKILL.md` with `name` and `description` frontmatter, plus optional `scripts/`, `references/`, and `assets/` subdirectories. Project-level skills live at `<workspace>/.codebuddy/skills/` and override user-level skills when both define the same skill name.

CodeBuddy auto-discovers skills under both locations and exposes each `SKILL.md`'s frontmatter (name + description) in the model's available-skills list at session start. The model loads a skill's full body on demand by calling `use_skill` with the skill's `name`.

## Subagent dispatch via `task`

CodeBuddy's `task` tool supports two modes:

- **Synchronous subagent.** Pass `subagent_name` (e.g. `code-explorer`) and `prompt`. The subagent runs to completion and returns its final message; the parent waits.
- **Async team member.** Also pass the `name` parameter (and optionally `team_name`, `mode`, `max_turns`). The task spawns in the background; team members can communicate via `send_message`.

For most Superpowers workflows (`subagent-driven-development`, `dispatching-parallel-agents`, `requesting-code-review`), use the synchronous mode unless you specifically need parallel long-running agents.

When a Superpowers skill asks for a "general-purpose subagent", `code-explorer` is the closest match for read-only investigation. For write work, you can either dispatch a team member or run the work inline — whichever the skill's fallback wording allows.

## Hooks

CodeBuddy IDE supports the same SessionStart / PreToolUse / PostToolUse / UserPromptSubmit / Stop / PreCompact / SessionEnd events as Claude Code, configured via `.codebuddy/settings.json` (project) or `~/.codebuddy/settings.json` (user). The hook-output JSON schema also matches Claude Code's `hookSpecificOutput.additionalContext` shape. CodeBuddy exports `CODEBUDDY_PROJECT_DIR` (and `CLAUDE_PROJECT_DIR` for compatibility) to hook scripts.

See `https://www.codebuddy.cn/docs/ide/Features/Hooks` for the official contract.
