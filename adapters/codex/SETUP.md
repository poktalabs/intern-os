# Codex adapter

Codex discovers skills under `~/.agents/skills` and `~/.codex/skills` (or the configured Codex home). Install the framework resources and the Codex skills separately. Existing skills may contain local customizations: back them up and review conflicts before replacing them. Do not install the Claude Code skills or hooks as Codex commands.

From the repository root, copy `intern-os/` into the `intern-os` skill directory, then overlay `adapters/codex/skills/intern-os/SKILL.md`. Install each other directory under `adapters/codex/skills/` as a separate skill directory. If `session-wrap` already exists, retain or reconcile its local policies rather than silently replacing it. Restart Codex after installation.

For a fresh installation with no existing skills of these names:

```bash
skills_dir="${CODEX_HOME:-$HOME/.codex}/skills"
mkdir -p "$skills_dir/intern-os"
cp -R intern-os/. "$skills_dir/intern-os/"
cp adapters/codex/skills/intern-os/SKILL.md "$skills_dir/intern-os/SKILL.md"
for name in checkpoint latest session-wrap export-sessions workstream-kickoff; do
  if [ -e "$skills_dir/$name" ]; then
    printf 'Skipping existing skill: %s\n' "$name" >&2
  else
    cp -R "adapters/codex/skills/$name" "$skills_dir/$name"
  fi
done
```

For upgrades, back up and reconcile the existing `intern-os` directory first; do not run the fresh-install example over customizations. Also inspect `~/.agents/skills` for duplicate names, since discovery from both roots can expose competing skills.

Verify that `tick --version` works, each installed skill has a `SKILL.md`, and Codex discovers `$intern-os`, `$checkpoint`, `$latest`, `$session-wrap`, `$export-sessions`, and `$workstream-kickoff`. The kickoff scaffold requires Python 3. Skills are invoked using `$` in Codex; Claude slash commands and lifecycle hooks are not installed by this adapter. Export coverage is deliberately limited: the Claude exporter does not migrate Codex session history.

See `../generic/SETUP.md` for workspace prerequisites. Resolve workstreams by exact path and retain existing harness bindings. Do not add or replace another harness's configuration.
