#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

python3 - "$REPO_ROOT" <<'PY'
import json
import sys
from pathlib import Path

repo_root = Path(sys.argv[1])

def load_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))

def assert_equal(actual, expected, label):
    if actual != expected:
        raise AssertionError(f"{label}: expected {expected!r}, got {actual!r}")

def assert_truthy(value, label):
    if not value:
        raise AssertionError(f"{label}: expected truthy value, got {value!r}")

# 1. Plugin manifest shape mirrors the other harness manifests.
manifest = load_json(repo_root / ".codebuddy-plugin" / "plugin.json")
assert_equal(manifest.get("name"), "superpowers", "plugin name")
assert_truthy(manifest.get("version"), "plugin version")
assert_equal(manifest.get("skills"), "./skills/", "skills path")
for required in ("description", "author", "license", "homepage", "repository"):
    assert_truthy(manifest.get(required), f"plugin {required}")

# 2. User-level settings template carries a SessionStart hook with the
#    documented matcher and a placeholder for the user's checkout path.
template = load_json(repo_root / ".codebuddy-plugin" / "settings.json")
session_start = template.get("hooks", {}).get("SessionStart", [])
if not session_start:
    raise AssertionError("user-level template missing SessionStart hooks")
matcher = session_start[0].get("matcher")
assert_equal(matcher, "startup", "user-level SessionStart matcher")
command = session_start[0]["hooks"][0]["command"]
if "SUPERPOWERS_REPO_PATH" not in command:
    raise AssertionError(
        "user-level template must use SUPERPOWERS_REPO_PATH placeholder"
    )
if "session-start" not in command:
    raise AssertionError("user-level template must dispatch run-hook.cmd session-start")

# 3. Project-level settings ship a working hook for dogfooding the repo
#    itself in CodeBuddy IDE.
project_settings = load_json(repo_root / ".codebuddy" / "settings.json")
project_session_start = project_settings.get("hooks", {}).get("SessionStart", [])
if not project_session_start:
    raise AssertionError("project-level settings missing SessionStart hooks")
assert_equal(
    project_session_start[0].get("matcher"),
    "startup",
    "project-level SessionStart matcher",
)
project_command = project_session_start[0]["hooks"][0]["command"]
if "$CODEBUDDY_PROJECT_DIR" not in project_command:
    raise AssertionError(
        "project-level settings must use $CODEBUDDY_PROJECT_DIR so the file is "
        "portable across clones"
    )
if "session-start" not in project_command:
    raise AssertionError("project-level settings must dispatch session-start")

# 4. Tool mapping reference exists and covers the actions the bootstrap
#    promises in skills/using-superpowers/SKILL.md.
mapping = (repo_root / "skills" / "using-superpowers" / "references" / "codebuddy-tools.md").read_text(encoding="utf-8")
for token in (
    "read_file",
    "write_to_file",
    "replace_in_file",
    "execute_command",
    "search_content",
    "search_file",
    "use_skill",
    "task",
    "CODEBUDDY.md",
    "~/.codebuddy/skills/",
):
    if token not in mapping:
        raise AssertionError(f"codebuddy-tools.md must mention {token}")

# 5. The Platform Adaptation pointer in SKILL.md links to the new mapping.
skill_md = (repo_root / "skills" / "using-superpowers" / "SKILL.md").read_text(encoding="utf-8")
if "codebuddy-tools.md" not in skill_md:
    raise AssertionError(
        "using-superpowers SKILL.md must link to codebuddy-tools.md from "
        "Platform Adaptation"
    )

# 6. .version-bump.json keeps the CodeBuddy manifest in lockstep with
#    the rest of the harness manifests on every release.
version_config = load_json(repo_root / ".version-bump.json")
version_entries = version_config.get("files")
if not isinstance(version_entries, list):
    raise AssertionError(".version-bump.json must contain a files list")
if not any(
    entry.get("path") == ".codebuddy-plugin/plugin.json"
    and entry.get("field") == "version"
    for entry in version_entries
    if isinstance(entry, dict)
):
    raise AssertionError(
        ".version-bump.json must update .codebuddy-plugin/plugin.json version"
    )

# 7. The codex-plugin sync excludes the CodeBuddy directories so they
#    don't leak into the embedded plugin shipped to the Codex fork.
sync_script = (repo_root / "scripts" / "sync-to-codex-plugin.sh").read_text(encoding="utf-8")
for needed in ('"/.codebuddy/"', '"/.codebuddy-plugin/"'):
    if needed not in sync_script:
        raise AssertionError(
            f"scripts/sync-to-codex-plugin.sh EXCLUDES must list {needed} so the "
            "CodeBuddy directories never ship to the Codex plugin fork"
        )

print("CodeBuddy plugin manifest, settings, and tool mapping look good")
PY
