# Installing the Claude Code configuration

These files belong at `.claude/` in the repository root. They are staged here
instead because remote tooling is not permitted to write into a `.claude/`
directory — a sensible guard, since that directory controls what Claude Code is
allowed to do.

**Move them into place once, from the repository root:**

```powershell
New-Item -ItemType Directory -Force -Path .claude\commands, .claude\agents | Out-Null
Move-Item docs\claude-code-setup\settings.json  .claude\       -Force
Move-Item docs\claude-code-setup\commands\*.md  .claude\commands\ -Force
Move-Item docs\claude-code-setup\agents\*.md    .claude\agents\   -Force
Remove-Item docs\claude-code-setup -Recurse -Force
```

Bash equivalent:

```bash
mkdir -p .claude/commands .claude/agents
mv docs/claude-code-setup/settings.json .claude/
mv docs/claude-code-setup/commands/*.md .claude/commands/
mv docs/claude-code-setup/agents/*.md   .claude/agents/
rm -rf docs/claude-code-setup
```

Then commit. `.gitignore` already tracks `.claude/settings.json`, `commands/`
and `agents/` while ignoring per-user state such as
`.claude/settings.local.json`.

## What you are installing

**`settings.json`** — permissions. Reading and editing `Code/` and `docs/`, and
read-only git, run without prompting. Running R scripts, `git push` and `gh`
prompt first. Writing anywhere under `Output/`, `Data/` or `spatialData/`,
reading `.Renviron` or `Code/Admin/`, and `rm`, `git reset --hard`,
`git clean` and force-pushes are denied outright.

Adjust it if it is too tight. It is deliberately conservative because the
rasters under `Output/` represent months of CHPC compute and are not
reproducible in a session.

**Commands** — type `/` in Claude Code to see them:

| | |
|---|---|
| `/null-model` | Run the pool-size null model, with the pre-flight checks that stop it silently reusing a stale cache |
| `/audit-numbers` | Trace a number in the manuscript back to the file that produced it |
| `/figure-family` | Regenerate a complete raster or figure family, never one layer |
| `/plan-check` | Reconcile the plan against what is actually on disk |

**Agents** — invoke by asking for them by name:

| | |
|---|---|
| `methods-reviewer` | Adversarial review of an analysis or a passage, in the voice of a *J Appl Ecol* reviewer |
| `provenance-tracer` | Works out which of the ~90 scripts produced a given output, and whether it is still current |

## Checking it worked

```bash
claude
```

Then `/help` should list the four commands, and `CLAUDE.md` should be picked up
automatically. Ask it "what is the critical path on this project right now?" —
it should tell you about the binarisation gap without being pointed at it.
