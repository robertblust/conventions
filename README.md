# Robert Blust — Conventions

How the robertblust, guestgraph and companygraph organizations write and work. Every repository of the family vendors this at a pinned release, and these are the files it reads first:

- `conventions/WRITING.md` — one voice, three registers, English and German, and how a text is made.
- `conventions/WORKING.md` — git and GitHub: branches, merge commits, identity, releases, pins.
- `conventions/REPOSITORIES.md` — the family, and what pins what.
- `conventions/PINS.md` — how a member declares its pins in `pins.json`, for the family resync.
- `conventions/WRITER.md`, `conventions/TRANSLATOR.md`, `conventions/EDITOR.md` and `conventions/BACKREADER.md` — the four roles that make a text: what each takes, produces and never does.
- `conventions/GLOSSARY.md` — every family term in its fixed English and German form.
- `conventions/GERMAN.md` — what Swiss Standard German asks beyond its marks: the Swiss words, the habits to avoid, the forms a check refuses and the owner's choices.

A member's `AGENTS.md` opens with a block that names them and tells any agent to read them first, in plain words and naming no vendor. `CLAUDE.md` is the vendor adapter, `@AGENTS.md` and an import line for each of `WRITING.md`, `WORKING.md` and `REPOSITORIES.md`; the four briefs, the glossary and `GERMAN.md` are read by the agent adapters below, not by every session. Another vendor's adapter would be added the same way the day it is needed. The block and the files are written by a script and checked in CI, so a copy that drifts from its release turns a build red rather than quietly diverging.

## Taking it into a repository

Once, from the repository's root, naming the release to follow:

```sh
printf '{ "repo": "robertblust/conventions", "tag": "v1.6.0" }\n' > conventions.json
curl -fsSL https://raw.githubusercontent.com/robertblust/conventions/v1.6.0/conventions/conventions-sync -o /tmp/conventions-sync
sh /tmp/conventions-sync sync
```

From then on the script is vendored with the rest, and the two commands are:

```sh
sh conventions/conventions-sync check   # exit 1 with one ✗ line per thing that differs
sh conventions/conventions-sync sync    # bring the copy to the release conventions.json names
```

`sync` also points `core.hooksPath` at the vendored `conventions/hooks` in a member's clone. This repository is the source rather than a member, its own `conventions.json` carries no pin, and `sync` does not run here, so run `git config core.hooksPath conventions/hooks` once by hand instead. `sync` also appends to a member's own `.gitignore` the line that keeps an agent tool's local settings out of the repository, because those settings can hold a secret and an ignore kept on one machine does not travel with a clone; `check` fails where the line is missing or the file is tracked, and this repository carries the line in its `.gitignore` by hand.

The hook judges a commit by the seats of the member's governing instance: the member itself where it holds a `.companygraph/manifest.json`, and otherwise its organization's `mental-model` at the local path `REPOSITORIES.md` gives. A repository whose seats are another instance's names that instance by its local path under `governing-instance`, and the hook takes it before either, because a name is a choice and the other two are inferred. No runner reads a path on the owner's machine, so the job below skips its seat check for such a member and says so, and the hook is the one place the seat is held:

```json
{ "repo": "robertblust/conventions", "tag": "v1.66.0", "governing-instance": "~/git/acme/mental-model" }
```

Then add `.github/workflows/conventions.yml`, which calls the job every member runs:

```yaml
name: conventions
on:
  push:
    branches: [main]
  pull_request:
jobs:
  conventions:
    uses: robertblust/conventions/.github/workflows/check.yml@v1.6.0
```

The tag in `uses:` and the tag in `conventions.json` must agree; the job fails when they do not. GitHub names a check from a reusable workflow after the caller and the called job, so the context to require in the branch ruleset is `conventions / conventions`, beside the job that runs the repository's own suite. To take a new release, move both tags, run `sync` and commit what changed. A member still on v1.2.0 runs `sync` twice the first time, because the v1.2.0 script does not know about the files later releases add; from v1.3.0 on, the script fetches its own new version first and one `sync` is enough.

Then four agent adapters, written once beside `CLAUDE.md` and kept as they are. They are a vendor's syntax, which is why they are not vendored with the shared files; another vendor's adapters would go in that vendor's place the same way. `.claude/agents/writer.md`:

```markdown
---
name: writer
description: Drafts or revises English text in the family voice from a brief — a page, a README, release notes, an agent file. Use it whenever a task is to write or rewrite prose rather than code.
tools: Read, Grep, Glob, Edit
---
Read `conventions/WRITING.md`, `conventions/GLOSSARY.md` and `conventions/WRITER.md` before anything else, and follow them. Report in the reply register of `WRITING.md`: what you wrote, what you changed and which claims you could not trace to the brief or the repository.
```

And `.claude/agents/translator.md`:

```markdown
---
name: translator
description: Makes the Swiss Standard German of a page whose English the owner has reviewed, from the English and against the German already there, and reports each value it changed with a reason. Use it only after the English review, never on a draft; the editor and the back-reader follow it.
tools: Read, Grep, Glob, Edit
---
Read `conventions/WRITING.md`, `conventions/GLOSSARY.md`, `conventions/GERMAN.md` and `conventions/TRANSLATOR.md` before anything else, and follow them. Report in the reply register of `WRITING.md`: per value you changed, the German and one line of why; then your doubts with the options you weighed; and any element you left because its English is not reviewed.
```

`.claude/agents/editor.md`:

```markdown
---
name: editor
description: Reads a page's Swiss Standard German without the English, corrects it by rule and flags what the owner should choose. Use it after the translator, never with the English in its input.
tools: Read, Grep, Glob
---
Read `conventions/WRITING.md`, `conventions/GLOSSARY.md`, `conventions/GERMAN.md` and `conventions/EDITOR.md` before anything else, and follow them. Read only the German you are given; never open a file that holds the page's English.
```

And `.claude/agents/backreader.md`:

```markdown
---
name: backreader
description: Renders a page's Swiss Standard German into literal English without having seen the English, so the dispatching session can see what the German actually says. Use it after the editor.
tools: Read
---
Read `conventions/BACKREADER.md` before anything else, and follow it. Read only the German you are given; never open a file that holds the page's English.
```

None has a shell or git, because a role edits or reports and the session that invoked it commits when the owner asks. The editor and the back-reader cannot edit either: what they return is written by the session that holds the English, since the one thing each of them must not do is read it.

A folder that is someone else's prose — a vendored core, a copied specification — is listed under `exclude` in `conventions.json` and is not scanned. A folder of German prose is listed there too, because the scan reads no language and a German word such as `Organisation` would be a hit:

```json
{ "repo": "robertblust/conventions", "tag": "v1.6.0", "exclude": ["meta"] }
```

The same job holds every member's Markdown to the one form `WRITING.md` gives it, with the rules in `.markdownlint-cli2.jsonc` and `conventions/markdown-rules.cjs`, so a table an editor reformatted fails until it is back in the family's form. `sh conventions/conventions-format` names each file and line that differs and `sh conventions/conventions-format fix` rewrites them. It needs Node 22 or later, since the rules are markdownlint's and npx fetches the version the script pins. What git ignores is left out, so a scratch folder a member keeps untracked does not fail a run here that the job, which checks out tracked files only, never sees.

What a member receives at its root rather than under `conventions/` sits there because something other than this family reads it there. `CLAUDE.md` is the vendor adapter an agent harness reads there before it does anything. `.markdownlint-cli2.jsonc` is the rule set under the name markdownlint-cli2 and every editor plugin built on it discovers on its own. `SECURITY.md` says how to report a vulnerability in private, and GitHub shows it on a repository's Security tab under that name; it names “this repository” and no owner, so the same text reads true in all three organizations. Each is vendored and hashed like everything else, so an editor and the shared job read the same rules, a finder reads the same policy wherever they land, and a member that edits one locally is named by `check`.

`.vscode/settings.json` and `.vscode/extensions.json` ask VS Code to format Markdown on save with that same library, and neither is in git. Every member ignores `.vscode/`, because VS Code reads one settings file per repository and merges nothing, so that file has to hold every tool and language a member uses and is nobody else's to own. `sync` writes each from the copy under `conventions/` where a member has none and never over one that is there, so a fresh clone formats on save without anyone setting it up, and nothing checks what a member then does with it. The extension reads `customRules` from the rule set the same way the script does, so the delimiter-row rule runs in the editor too — but it is JavaScript, and VS Code runs no JavaScript from a workspace that has not been trusted, so the first open of a fresh clone answers that prompt before the form is whole.

The form has its own list of what it leaves alone, `format-exclude`, because the two checks skip a folder for different reasons. The prose check skips a spec that quotes the words it scans for, and nothing about that spec's tables is anyone else's; the form skips what another repository formats, a vendored copy or a fixture. A member that names no `format-exclude` is formatted as its `exclude` says:

```json
{ "repo": "robertblust/conventions", "tag": "v1.20.0", "exclude": ["meta", "docs/superpowers"], "format-exclude": ["meta"] }
```

## Layout

The repository mirrors what it vendors. The shared files sit under `conventions/` here exactly as they will in a member, and the root `AGENTS.md` carries the block a member's `AGENTS.md` opens with, so both read the same in the source and in every copy.

## Releasing

A tag and a GitHub Release with notes in the prose register: what changed, what breaks, how to take it. Any change to a vendored file is at least a minor release, because it makes every copy stale. A change to the block's shape or the script's commands is a major. Before tagging, set the version in the first line of `AGENTS.md` to the new tag, and set `CONVENTIONS_RELEASE` in `.github/workflows/check.yml` to the same tag; a test fails when the two disagree. The family resync moves the members that take the release, as the next section says.

## Keeping the family in step

`node family/report.mjs` reads every member's pins from GitHub — the members from the table in `conventions/REPOSITORIES.md`, and from each member's `main` its `pins.json` and the files a pin can sit in — and sets each against what its upstream offers: the latest release for a tag, the head of `main` for a commit. It writes `dist/resync-<date>.md` for a reader and `dist/resync-<date>.json` for the run, overwrites both when it runs again the same day, and changes nothing else. It needs `gh` with read access to the three organizations. The report also runs every weekday at 17:00 Swiss time, from `.github/workflows/report.yml`, and puts what it found in this repository's issue `Family resync report`, so the family's state is waiting at the end of the day without anyone asking for it. That run only reads the members and writes the issue; running chains stays the owner's choice.

`node family/resync.mjs dist/resync-<date>.json all`, or chain numbers from the report or members' names in place of `all`, moves the chosen chains and members level by level: one pull request per member, merged once its required check passes, and a minor release wherever a later level takes the member by tag. A member's name, as `conventions/REPOSITORIES.md` lists it, moves that member alone: its pins the report shows behind, and nothing downstream of it, which the run record names as left for a later run and the next report offers as chains of their own. A member named alone is released only where something else in the run takes it by tag. A pull request merged into `main` that moved one of a member's declared pins counts as the run's own work, the fix that came with the move included, so a member fixed by hand after a block is released by the next run, with notes that name the pull request, and the report names it in the member's release chain; any other work on its main still blocks. A pin moved is judged by the value it reads in its file at the merge commit's first parent, which is what the pull request changed on main, and at the merge. A pin that reads a value at only one of them was added or dropped rather than moved, so a pull request that brings in or drops a dependency is work like any other. A conventions or service-conventions pin never counts, because what takes the member re-syncs those files from their own source. Such a pin is a chain of its member alone, and moving only it releases nothing; its pull request's branch is `resync-vendored-<date>`, so the next report does not offer that merge as a release either. It blocks a member rather than guess, holds what is downstream of it, and writes `dist/resync-run-<date>.md`. A download cut off or a render timed out under load fails once and passes when tried again, where a real failure fails twice, so a failing step or required check is tried once more before a member blocks, and the run record names each retry. A member whose `main` already holds its moved pins is left as it is, and a member that a run merged but did not release is offered again in the next report as a chain of its own. `--dry-run` stops each member at its local commit, on its own `dry-run-<date>` branch, so a later real run starts clean. `node family/resync.mjs --clean-dry-runs` then removes every such worktree and its branch from every member clone, without reaching GitHub. Two runs at once open the same `resync-<date>` branches and move the same pins twice, so a run refuses to start beside another. It holds `family-resync.lock` in the clone's git directory, which every worktree of the clone shares, and refuses while the run that holds it is alive. It then refuses while a member has an open `resync-` pull request that no real run in this checkout opened or took on today, as `dist/resync-own-<date>.json` records each one the moment it has a url, so one left open on an earlier day refuses until it is merged or closed. `--force` runs beside such a pull request and never beside a live lock; the lock of a run that died is taken over. `conventions/WORKING.md` says why the run may merge on its own. The `family-report` and `family-resync` skills in `.claude/skills/` are how an agent runs the two.

A member joins by adding `pins.json`, as `conventions/PINS.md` describes. Until it does, the report shows its pins as unmanaged and the run leaves it alone.

## Tests

`sh test/run.sh` runs the scripts against temporary members with this checkout as the source. `sh conventions/conventions-check` and `sh conventions/conventions-format` run over this checkout itself. The prose check leaves out `docs/superpowers/`, because a spec or plan quotes the list it scans for, and the form does not; both leave out `.superpowers/`, tooling scratch that is not prose. CI runs all three, and `shellcheck` over the shell.

Apache 2.0.
