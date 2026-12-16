#!/bin/sh
# Runs the sync script against a temporary member, with this checkout as the source, so the
# test needs no network and no tag. Every assertion prints one line; the run fails if any
# assertion failed.
set -eu
HERE=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
MEMBER=$TMP/member
mkdir -p "$MEMBER"
fails=0
ok()  { echo "✓ $1"; }
bad() { echo "✗ $1"; fails=$((fails + 1)); }
run() { (cd "$MEMBER" && CONVENTIONS_SOURCE="$HERE" sh "$HERE/conventions/conventions-sync" "$@"); }

printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0" }\n' > "$MEMBER/conventions.json"
printf '# member — working conventions\n\nIts own text.\n' > "$MEMBER/AGENTS.md"

# sync vendors the files and writes the block
run sync > /dev/null
for f in WRITING.md WORKING.md REPOSITORIES.md PINS.md WRITER.md TRANSLATOR.md GLOSSARY.md GERMAN.md EDITOR.md BACKREADER.md AGENTS.md conventions-sync conventions-check conventions-format markdown-rules.cjs vscode-settings.json vscode-extensions.json manifest.json; do
  [ -f "$MEMBER/conventions/$f" ] || bad "sync did not write conventions/$f"
done
# The design check reads the refused forms from this block, one "form → replacement" a line.
banned=$(awk '/^```banned$/{f=1;next} /^```$/{f=0} f' "$MEMBER/conventions/GERMAN.md" 2>/dev/null || true)
if [ -n "$banned" ] && ! printf '%s\n' "$banned" | grep -qv '^[^→]\{1,\} → [^→]\{1,\}$'
then ok "GERMAN.md's banned block is one form → replacement a line"
else bad "GERMAN.md's banned block is missing or has a line that is not form → replacement"
fi
# The rule set goes to the member's root, because markdownlint-cli2 and the editor plugins on it
# read it there and nowhere else.
if [ -f "$MEMBER/.markdownlint-cli2.jsonc" ]; then ok "sync writes the rule set at the member's root"; else bad "sync did not write the rule set at the member's root"; fi
if cmp -s "$MEMBER/.markdownlint-cli2.jsonc" "$HERE/.markdownlint-cli2.jsonc"
then ok "the root rule set is byte-identical to the source"; else bad "the root rule set differs from the source"; fi
# The security policy goes there too, because GitHub reads it at the root and shows it on the
# Security tab.
if cmp -s "$MEMBER/SECURITY.md" "$HERE/SECURITY.md"
then ok "sync writes the security policy at the member's root, byte-identical"; else bad "the member's SECURITY.md is missing or differs from the source"; fi
if grep -q '"SECURITY\.md": "sha256:' "$MEMBER/conventions/manifest.json"
then ok "the manifest hashes the security policy"; else bad "the manifest does not hash SECURITY.md"; fi
# The two editor files are the member's own: written where it has none, never over one it has.
for f in .vscode/settings.json .vscode/extensions.json; do
  if [ -f "$MEMBER/$f" ]; then ok "sync seeds $f where a member has none"; else bad "sync did not seed $f"; fi
done
printf '{ "java.compile.nullAnalysis.mode": "automatic" }\n' > "$MEMBER/.vscode/settings.json"
run sync > /dev/null
if [ "$(cat "$MEMBER/.vscode/settings.json")" = '{ "java.compile.nullAnalysis.mode": "automatic" }' ]
then ok "sync leaves a settings file the member already has"
else bad "sync overwrote the member's own settings file: $(cat "$MEMBER/.vscode/settings.json")"
fi
if ! grep -q '"\.vscode/settings\.json"' "$MEMBER/conventions/manifest.json"
then ok "a seeded file is not hashed into the manifest, so the member may edit it"
else bad "a seeded file was hashed into the manifest"
fi
cp "$MEMBER/conventions/vscode-settings.json" "$MEMBER/.vscode/settings.json"
if [ -x "$MEMBER/conventions/conventions-check" ]; then ok "conventions-check is vendored executable"; else bad "conventions-check is not vendored executable"; fi
if [ -x "$MEMBER/conventions/conventions-format" ]; then ok "conventions-format is vendored executable"; else bad "conventions-format is not vendored executable"; fi
if grep -q '^<!-- conventions · v1.0.0 -->$' "$MEMBER/AGENTS.md" && grep -q '^<!-- end conventions -->$' "$MEMBER/AGENTS.md"
then ok "sync writes the block with the pinned tag"; else bad "block missing or unversioned"; fi
if head -1 "$MEMBER/AGENTS.md" | grep -q '^<!-- conventions'; then ok "the block is the first line"; else bad "the block is not first"; fi
if grep -q '^Its own text\.$' "$MEMBER/AGENTS.md"; then ok "the member's own text survives"; else bad "the member's own text was lost"; fi
if cmp -s "$MEMBER/conventions/WRITING.md" "$HERE/conventions/WRITING.md"; then ok "a vendored file is byte-identical"; else bad "a vendored file differs from the source"; fi
if [ -x "$MEMBER/conventions/conventions-sync" ]; then ok "the vendored script is executable"; else bad "the vendored script is not executable"; fi
if grep -q '"tag": "v1.0.0"' "$MEMBER/conventions/manifest.json" && grep -q '"conventions/WORKING.md": "sha256:' "$MEMBER/conventions/manifest.json"
then ok "the manifest records the tag and a hash per file"; else bad "the manifest is incomplete"; fi
if grep -q '"\.markdownlint-cli2\.jsonc": "sha256:' "$MEMBER/conventions/manifest.json"
then ok "the manifest hashes a root file under its root path"; else bad "the manifest does not hash the root file"; fi
if python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$MEMBER/conventions/manifest.json" 2> /dev/null
then ok "the manifest is valid JSON with both lists in it"; else bad "the manifest is not valid JSON"; fi

# check passes on a fresh sync
if run check > /dev/null; then ok "check passes after sync"; else bad "check fails after sync"; fi

# a second sync changes nothing
cp "$MEMBER/AGENTS.md" "$TMP/agents.before"
run sync > /dev/null
if cmp -s "$MEMBER/AGENTS.md" "$TMP/agents.before"; then ok "a second sync leaves AGENTS.md unchanged"; else bad "a second sync rewrote AGENTS.md"; fi

# an edited vendored file is named
echo "edited here" >> "$MEMBER/conventions/WORKING.md"
out=$(run check 2>&1 || true)
if echo "$out" | grep -q 'conventions/WORKING.md differs'; then ok "check names an edited vendored file"; else bad "check missed an edited file: $out"; fi
run sync > /dev/null

# an edited root file is named, as an edited vendored one is
printf '\n' >> "$MEMBER/.markdownlint-cli2.jsonc"
out=$(run check 2>&1 || true)
if echo "$out" | grep -q '\.markdownlint-cli2.jsonc differs'; then ok "check names an edited root file"; else bad "check missed an edited root file: $out"; fi
rm "$MEMBER/.markdownlint-cli2.jsonc"
out=$(run check 2>&1 || true)
if echo "$out" | grep -q '\.markdownlint-cli2.jsonc is missing'; then ok "check names a missing root file"; else bad "check missed a missing root file: $out"; fi
# a policy a member wrote for itself is named like any edited root file, and sync replaces it
printf 'our own policy\n' > "$MEMBER/SECURITY.md"
out=$(run check 2>&1 || true)
if echo "$out" | grep -q 'SECURITY.md differs'; then ok "check names a security policy a member wrote for itself"; else bad "check missed a member's own SECURITY.md: $out"; fi
rm "$MEMBER/SECURITY.md"
out=$(run check 2>&1 || true)
if echo "$out" | grep -q 'SECURITY.md is missing'; then ok "check names a missing security policy"; else bad "check missed a missing SECURITY.md: $out"; fi
printf 'our own policy\n' > "$MEMBER/SECURITY.md"
run sync > /dev/null
if run check > /dev/null; then ok "sync restores the root files"; else bad "sync did not restore the root files: $(run check 2>&1)"; fi
if cmp -s "$MEMBER/SECURITY.md" "$HERE/SECURITY.md"
then ok "sync replaces a member's own security policy with the release's"; else bad "sync left a member's own SECURITY.md"; fi

# what an earlier release vendored and this one does not is removed by sync and named until then
printf 'the old rule set\n' > "$MEMBER/conventions/markdown.markdownlint-cli2.jsonc"
out=$(run check 2>&1 || true)
if echo "$out" | grep -q 'conventions/markdown.markdownlint-cli2.jsonc is what an earlier release vendored'
then ok "check names a file the release no longer carries"; else bad "a retired file was not named: $out"; fi
run sync > /dev/null
if [ ! -f "$MEMBER/conventions/markdown.markdownlint-cli2.jsonc" ]
then ok "sync removes a file the release no longer carries"; else bad "sync left a retired file in place"; fi
if run check > /dev/null; then ok "check passes once the retired file is gone"; else bad "check still fails after the retired file was removed: $(run check 2>&1)"; fi

# an edited block is caught, and sync repairs it
sed -i.bak 's/^- .conventions\/WRITING.md.*$/- gone/' "$MEMBER/AGENTS.md" && rm -f "$MEMBER/AGENTS.md.bak"
out=$(run check 2>&1 || true)
if echo "$out" | grep -q 'block in AGENTS.md'; then ok "check catches an edited block"; else bad "check missed an edited block: $out"; fi
run sync > /dev/null
if run check > /dev/null; then ok "sync repairs the block"; else bad "sync did not repair the block"; fi

# a member with no AGENTS.md gets one
rm "$MEMBER/AGENTS.md"
run sync > /dev/null
if [ -f "$MEMBER/AGENTS.md" ] && run check > /dev/null; then ok "sync creates AGENTS.md when there is none"; else bad "sync did not create AGENTS.md"; fi

# a moved pin is reported until sync runs
sed -i.bak 's/v1\.0\.0/v9.9.9/' "$MEMBER/conventions.json" && rm -f "$MEMBER/conventions.json.bak"
out=$(run check 2>&1 || true)
if echo "$out" | grep -q 'names v9.9.9'; then ok "check reports a pin the copy does not match"; else bad "check missed a moved pin: $out"; fi

# no pin is an error, not a default
rm "$MEMBER/conventions.json"
out=$(run check 2>&1 || true)
if echo "$out" | grep -q 'no conventions.json'; then ok "a member without a pin is an error"; else bad "a missing pin was not reported: $out"; fi

# a wrong command prints usage
out=$(run frobnicate 2>&1 || true)
if echo "$out" | grep -q '^usage:'; then ok "an unknown command prints usage"; else bad "no usage on an unknown command: $out"; fi

# A tool's local settings are ignored by the member's own .gitignore, which a clone carries, and
# check names the file wherever it is tracked. A nested copy on disk proves the pattern is
# written as itself and not expanded by the shell.
IG=$TMP/ignores
mkdir -p "$IG/sub/.claude"
irun() { (cd "$IG" && CONVENTIONS_SOURCE="$HERE" sh "$HERE/conventions/conventions-sync" "$@"); }
printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0" }\n' > "$IG/conventions.json"
printf 'node_modules' > "$IG/.gitignore"
printf '{}\n' > "$IG/sub/.claude/settings.local.json"
git -C "$IG" init -q
irun sync > /dev/null 2>&1
if grep -qx 'node_modules' "$IG/.gitignore" && grep -qxF '**/.claude/settings.local.json' "$IG/.gitignore"
then ok "sync appends the ignore line and keeps the member's own, even after a last line with no newline"
else bad "sync did not append the ignore line cleanly: $(cat "$IG/.gitignore")"
fi
if [ "$(grep -c 'conventions-sync keeps' "$IG/.gitignore")" = 1 ]; then ok "the line comes under one comment saying who keeps it"; else bad "the comment is missing or repeated"; fi
cp "$IG/.gitignore" "$TMP/gitignore.before"
irun sync > /dev/null 2>&1
if cmp -s "$IG/.gitignore" "$TMP/gitignore.before"; then ok "a second sync leaves .gitignore unchanged"; else bad "a second sync rewrote .gitignore"; fi
if irun check > /dev/null 2>&1; then ok "check passes with the line in place"; else bad "check fails with the line in place: $(irun check 2>&1)"; fi
if git -C "$IG" -c core.excludesFile=/dev/null check-ignore -q sub/.claude/settings.local.json && git -C "$IG" -c core.excludesFile=/dev/null check-ignore -q .claude/settings.local.json
then ok "the line ignores the file at the root and below it, with no ignore outside the repository"
else bad "the line does not ignore the file without a global ignore"
fi
printf 'node_modules\n' > "$IG/.gitignore"
out=$(irun check 2>&1 || true)
if echo "$out" | grep -qF '.gitignore does not carry **/.claude/settings.local.json'; then ok "check names a missing ignore line"; else bad "check missed a missing ignore line: $out"; fi
cp "$TMP/gitignore.before" "$IG/.gitignore"
git -C "$IG" add -f sub/.claude/settings.local.json
out=$(irun check 2>&1 || true)
if echo "$out" | grep -q 'sub/.claude/settings.local.json is committed .* rotate'; then ok "check names a tracked settings file and says to rotate"; else bad "check missed a tracked settings file: $out"; fi
git -C "$IG" rm -q --cached sub/.claude/settings.local.json
if irun check > /dev/null 2>&1; then ok "check passes once the file is untracked"; else bad "check still fails once the file is untracked: $(irun check 2>&1)"; fi

# The seat hook: vendored, executable, in use where sync runs in a clone, and never over a
# hooks path a member set for itself or over hooks git already runs from its own directory.
printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0" }\n' > "$MEMBER/conventions.json"
run sync > /dev/null
if [ -x "$MEMBER/conventions/hooks/commit-msg" ]; then ok "sync writes the seat hook, executable"; else bad "sync did not write an executable seat hook"; fi
if grep -q '"conventions/hooks/commit-msg": "sha256:' "$MEMBER/conventions/manifest.json"
then ok "the manifest holds the seat hook to the release"; else bad "the manifest does not hash the seat hook"; fi
git -C "$MEMBER" init -q
out=$(run sync 2>&1)
if [ "$(git -C "$MEMBER" config core.hooksPath)" = "conventions/hooks" ]; then ok "sync points git at the hook"; else bad "sync did not set core.hooksPath"; fi
if echo "$out" | grep -q 'not cloned'; then ok "sync says core.hooksPath is local config a clone does not carry"; else bad "sync did not say core.hooksPath is not cloned: $out"; fi
git -C "$MEMBER" config core.hooksPath .husky
out=$(run sync 2>&1)
if [ "$(git -C "$MEMBER" config core.hooksPath)" = ".husky" ] && echo "$out" | grep -q 'core.hooksPath is .husky'; then ok "sync leaves a member's own hooks path, and says so"; else bad "sync overwrote or kept quiet about .husky: $out"; fi
git -C "$MEMBER" config --unset core.hooksPath
printf '#!/bin/sh\nexit 0\n' > "$MEMBER/.git/hooks/pre-commit"
printf '#!/bin/sh\nexit 0\n' > "$MEMBER/.git/hooks/post-checkout"
chmod +x "$MEMBER/.git/hooks/pre-commit" "$MEMBER/.git/hooks/post-checkout"
out=$(run sync 2>&1)
if [ -z "$(git -C "$MEMBER" config core.hooksPath || true)" ] && echo "$out" | grep -q 'holds post-checkout, pre-commit, which'
then ok "sync does not switch off hooks the member runs from git's own directory, and names them"
else bad "sync set core.hooksPath over existing hooks, or did not name them: $out"
fi
rm "$MEMBER/.git/hooks/pre-commit" "$MEMBER/.git/hooks/post-checkout"
git -C "$MEMBER" config core.hooksPath conventions/hooks

# The hook finds its organization's instance at the local path the list gives, and refuses only
# on the checker's refusal. A stand-in checker records its arguments and exits as told.
FAKEHOME=$TMP/home
mkdir -p "$FAKEHOME/git/acme/mental-model/model" "$FAKEHOME/git/acme/mental-model/.companygraph"
echo '{"tooling":"0.0.0"}' > "$FAKEHOME/git/acme/mental-model/.companygraph/manifest.json"
printf '| Repository | Title | Purpose | Default branch | Local path |\n| --- | --- | --- | --- | --- |\n| acme/mental-model | M | m | main | ~/git/acme/mental-model |\n' > "$MEMBER/repositories.test.md"
STUB=$TMP/stub
mkdir -p "$STUB"
printf 'require("fs").writeFileSync(process.env.STUB_ARGS, process.argv.slice(2).join(" ")); process.stdout.write(process.env.STUB_EXIT === "0" ? "stub: passed\\n" : "stub: refused on stdout\\n"); process.stderr.write("stub: exit " + process.env.STUB_EXIT + "\\n"); process.exit(Number(process.env.STUB_EXIT));\n' > "$STUB/cli.cjs"
git -C "$MEMBER" remote add origin https://github.com/acme/widget.git
try_commit() {
  ( cd "$MEMBER" && HOME=$FAKEHOME COMPANYGRAPH_CLI=$STUB/cli.cjs STUB_ARGS=$STUB/args STUB_EXIT=$1 \
      CONVENTIONS_REPOSITORIES=repositories.test.md git -c user.name=R -c user.email=r@x.io commit -q --allow-empty -m x 2>&1 )
}
if try_commit 0 > /dev/null && grep -q "commits $FAKEHOME/git/acme/mental-model --message" "$STUB/args"; then ok "the hook runs the check against its organization's instance"; else bad "the hook did not run the check against acme/mental-model: $(cat "$STUB/args" 2> /dev/null)"; fi
rm -f "$STUB/args"
if out=$(try_commit 3); then refused=0; else refused=1; fi
if [ "$refused" -eq 1 ] && [ -f "$STUB/args" ] && echo "$out" | grep -q 'stub: exit 3'
then ok "the hook refuses on the checker's refusal"; else bad "the hook let a refused commit through, or refused without the checker: $out"; fi
if out=$(try_commit 1) && echo "$out" | grep -q 'seat check did not run'; then ok "the hook lets a commit through when the checker cannot run, and says so"; else bad "the hook refused, or said nothing, when the checker could not run: $out"; fi
if out=$(try_commit 0) && ! echo "$out" | grep -q 'stub: passed'; then ok "a passing check prints nothing from the checker's stdout"; else bad "a passing check printed the checker's stdout: $out"; fi
if out=$(try_commit 3); then out="not refused: $out"; fi
if echo "$out" | grep -q 'stub: refused on stdout' && echo "$out" | grep -q 'git commit --author' && echo "$out" | grep -q 'WORKING.md'
then ok "a refusal keeps the checker's text and says how to fix the commit"; else bad "a refusal lost the checker's text or gave no fix: $out"; fi
rm -rf "$FAKEHOME/git/acme/mental-model"
if out=$(try_commit 3) && echo "$out" | grep -q 'no clone of acme/mental-model'; then ok "the hook names a missing instance clone and lets the commit through"; else bad "the hook refused, or did not name the missing clone: $out"; fi
# A member whose seats are another instance's names that instance in conventions.json by its local
# path, and the path it names wins over its organization's instance and over a manifest of its own.
mkdir -p "$FAKEHOME/git/acme/mental-model/.companygraph" "$FAKEHOME/elsewhere/model/.companygraph"
echo '{"tooling":"0.0.0"}' > "$FAKEHOME/git/acme/mental-model/.companygraph/manifest.json"
echo '{"tooling":"0.0.0"}' > "$FAKEHOME/elsewhere/model/.companygraph/manifest.json"
pin_before=$(cat "$MEMBER/conventions.json")
printf '{\n  "repo": "robertblust/conventions",\n  "tag": "v1.0.0",\n  "governing-instance": "~/elsewhere/model"\n}\n' > "$MEMBER/conventions.json"
rm -f "$STUB/args"
if try_commit 0 > /dev/null && grep -q "commits $FAKEHOME/elsewhere/model --message" "$STUB/args"
then ok "the instance conventions.json names wins over the organization's, with ~/ expanded"; else bad "the hook did not take the instance conventions.json names: $(cat "$STUB/args" 2> /dev/null)"; fi
mkdir -p "$MEMBER/.companygraph"
echo '{"tooling":"0.0.0"}' > "$MEMBER/.companygraph/manifest.json"
rm -f "$STUB/args"
if try_commit 0 > /dev/null && grep -q "commits $FAKEHOME/elsewhere/model --message" "$STUB/args"
then ok "the instance conventions.json names wins over a manifest of the member's own"; else bad "the member's own manifest won over the instance conventions.json names: $(cat "$STUB/args" 2> /dev/null)"; fi
if out=$(try_commit 1) && echo "$out" | grep -q 'seat check did not run here (exit 1); nothing else runs it here' && ! echo "$out" | grep -q "pull request's check"
then ok "where the checker cannot run for a named instance, the hook promises no pull request's check"; else bad "the hook promised a check no pull request runs for a named instance: $out"; fi
rm -rf "$MEMBER/.companygraph" "$FAKEHOME/elsewhere"
if out=$(try_commit 3) && echo "$out" | grep -q "no instance at $FAKEHOME/elsewhere/model"
then ok "the hook names a missing named instance and lets the commit through"; else bad "the hook refused, or did not name the missing named instance: $out"; fi
printf '%s\n' "$pin_before" > "$MEMBER/conventions.json"
rm -rf "$FAKEHOME/git/acme/mental-model"
rm -f "$MEMBER/repositories.test.md"

# The hook runs the checker through npx, which clones meta-model. Git exports GIT_INDEX_FILE to
# the hook in a linked worktree and for commit -a, and a clone that inherits it writes
# meta-model's index over the member's. A stand-in npx on the PATH refuses when any of git's
# repository variables reaches it, records what it was asked to run and where, and runs the
# command it was given with a stand-in checker that records where it ran. npx has to start
# outside the member, because inside meta-model npm takes the checkout for the package and
# finds no command, and the checker has to run inside it, because it reads git from there.
SEATED=$TMP/seated
NPXBIN=$TMP/npxbin
mkdir -p "$SEATED" "$NPXBIN" "$FAKEHOME/git/acme/mental-model/.companygraph"
echo '{ "name": "acme", "tooling" : "4.5.6" }' > "$FAKEHOME/git/acme/mental-model/.companygraph/manifest.json"
cat > "$NPXBIN/npx" << 'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "$NPX_ARGS"
pwd -P >> "$NPX_CWD"
for v in GIT_INDEX_FILE GIT_DIR GIT_WORK_TREE; do
  eval "val=\${$v:-}"
  if [ -n "$val" ]; then echo "npx stub: $v reached the checker as $val" >&2; exit 3; fi
done
while [ $# -gt 0 ]; do
  if [ "$1" = -c ]; then exec sh -c "$2"; fi
  shift
done
exit 0
EOF
cat > "$NPXBIN/companygraph" << 'EOF'
#!/bin/sh
printf '%s %s\n' "$(pwd -P)" "$*" >> "$CHECKER_RAN"
exit 0
EOF
chmod +x "$NPXBIN/npx" "$NPXBIN/companygraph"
seated() {
  ( cd "$1" && shift && HOME=$FAKEHOME PATH=$NPXBIN:$PATH NPX_ARGS=$TMP/npx-args NPX_CWD=$TMP/npx-cwd CHECKER_RAN=$TMP/checker-ran \
      CONVENTIONS_REPOSITORIES=repositories.test.md git -c user.name=R -c user.email=r@x.io "$@" 2>&1 )
}
git -C "$SEATED" init -q
mkdir -p "$SEATED/conventions/hooks"
cp "$HERE/conventions/hooks/commit-msg" "$SEATED/conventions/hooks/commit-msg"
printf '| Repository | Title | Purpose | Default branch | Local path |\n| --- | --- | --- | --- | --- |\n| acme/mental-model | M | m | main | ~/git/acme/mental-model |\n' > "$SEATED/repositories.test.md"
echo one > "$SEATED/a.txt"
git -C "$SEATED" remote add origin https://github.com/acme/widget.git
git -C "$SEATED" config core.hooksPath conventions/hooks
git -C "$SEATED" add -A
if out=$(seated "$SEATED" commit -q -m first); then ok "a commit in the main checkout passes the hook"; else bad "a commit in the main checkout failed: $out"; fi
if grep -q -- "^--yes --package @companygraph/meta-model@4.5.6 -c " "$TMP/npx-args" 2> /dev/null
then ok "the hook runs the checker at the release the governing manifest's tooling names"; else bad "npx was not asked for @companygraph/meta-model@4.5.6: $(cat "$TMP/npx-args" 2> /dev/null)"; fi
seated_top=$(cd "$SEATED" && pwd -P)
if [ "$(head -1 "$TMP/npx-cwd" 2> /dev/null)" != "$seated_top" ] && ! head -1 "$TMP/npx-cwd" | grep -q "^$seated_top/"
then ok "npx starts outside the member"; else bad "npx started inside the member: $(head -1 "$TMP/npx-cwd" 2> /dev/null)"; fi
if grep -qx -- "$seated_top commits $FAKEHOME/git/acme/mental-model --message $seated_top/.*COMMIT_EDITMSG" "$TMP/checker-ran" 2> /dev/null
then ok "the checker runs inside the member against its organization's instance"; else bad "the checker did not run inside the member: $(cat "$TMP/checker-ran" 2> /dev/null)"; fi
git -C "$SEATED" worktree add -q "$TMP/seated-side" -b side 2> /dev/null
echo two > "$TMP/seated-side/b.txt"
git -C "$TMP/seated-side" add b.txt
if out=$(seated "$TMP/seated-side" commit -q -m second); then ok "a commit in a linked worktree passes the hook"; else bad "a commit in a linked worktree failed: $out"; fi
if [ -z "$(git -C "$TMP/seated-side" status --porcelain 2>&1)" ] && [ "$(git -C "$TMP/seated-side" ls-files | tr '\n' ' ')" = "a.txt b.txt conventions/hooks/commit-msg repositories.test.md " ]
then ok "the worktree's index is its own after the commit"; else bad "the worktree's index was changed: $(git -C "$TMP/seated-side" status --porcelain 2>&1)"; fi
echo changed > "$SEATED/a.txt"
if out=$(seated "$SEATED" commit -q -a -m third); then ok "a commit -a passes the hook"; else bad "a commit -a failed: $out"; fi
if [ -z "$(git -C "$SEATED" status --porcelain 2>&1)" ] && [ "$(git -C "$SEATED" ls-files | tr '\n' ' ')" = "a.txt conventions/hooks/commit-msg repositories.test.md " ]
then ok "the index is its own after commit -a"; else bad "commit -a left the index changed: $(git -C "$SEATED" status --porcelain 2>&1)"; fi
if [ "$(wc -l < "$TMP/npx-args" | tr -d ' ')" = 3 ]; then ok "each of those commits ran the checker"; else bad "the checker did not run for every commit: $(cat "$TMP/npx-args")"; fi
rm -rf "$FAKEHOME/git/acme/mental-model"

# --- conventions-sync: a script that knows to re-exec fetches itself first ------------------
# This proves the mechanism for a script that already carries it: its own FILES is trimmed by
# hand to look like an older release's, but the re-exec code stays, which is the case every
# real upgrade from v1.3.0 onward is in. It does not prove anything about the real v1.2.0
# binary, which lacks the mechanism entirely and still needs sync run twice — see README.md.
SELFUPDATING=$TMP/selfupdating-conventions-sync
cp "$HERE/conventions/conventions-sync" "$SELFUPDATING"
sed -i.bak 's/^FILES="\(.*\) conventions-check.*"$/FILES="\1"/' "$SELFUPDATING" && rm -f "$SELFUPDATING.bak"
if grep '^FILES=' "$SELFUPDATING" | grep -q conventions-check; then bad "the trimmed FILES still names conventions-check"; fi
sed -i.bak 's/^ROOT_FILES="\(.*\) SECURITY\.md"$/ROOT_FILES="\1"/' "$SELFUPDATING" && rm -f "$SELFUPDATING.bak"
if grep '^ROOT_FILES=' "$SELFUPDATING" | grep -q SECURITY; then bad "the trimmed ROOT_FILES still names SECURITY.md"; fi
UPGRADE=$TMP/upgrade
mkdir -p "$UPGRADE"
printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0" }\n' > "$UPGRADE/conventions.json"
(cd "$UPGRADE" && CONVENTIONS_SOURCE="$HERE" sh "$SELFUPDATING" sync) > /dev/null
if [ -f "$UPGRADE/conventions/conventions-check" ]
then ok "a script that knows to re-exec vendors a file its own FILES lacks in one sync"
else bad "conventions-check is still missing after one sync from a script that knows to re-exec"
fi
if [ -f "$UPGRADE/SECURITY.md" ]
then ok "a script that knows to re-exec writes a root file its own ROOT_FILES lacks in one sync"
else bad "SECURITY.md is still missing after one sync from a script that knows to re-exec"
fi
if (cd "$UPGRADE" && CONVENTIONS_SOURCE="$HERE" sh conventions/conventions-sync check) > /dev/null
then ok "check passes after that one sync"
else bad "check failed after that one sync"
fi

# --- conventions-check: the prose tripwires, vendored ---------------------------------------
P=$TMP/prose
mkdir -p "$P/docs/kept" "$P/vendored"
pcheck() { (cd "$P" && sh "$HERE/conventions/conventions-check"); }

printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0" }\n' > "$P/conventions.json"
printf '# clean\n\nThe color of the license — like this — is fine.\n' > "$P/README.md"
if pcheck > /dev/null; then ok "conventions-check passes a clean tree"; else bad "conventions-check fails a clean tree: $(pcheck 2>&1)"; fi

printf 'The colour of it.\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'docs/kept/a.md:1: colour'; then ok "a British word is named with its file and line"; else bad "a British word was not named: $out"; fi

# A name is the company's and is quoted, not spelled: H1, guillemets, frontmatter and code are not read.
printf '# Verlustanalyse initialisieren\n\nFine prose.\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null; then ok "an H1 is not read for spelling"; else bad "an H1 was scanned: $(pcheck 2>&1)"; fi
printf 'The «Verlustanalyse initialisieren» feature and «Analyse & Recommend» too.\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null; then ok "text in guillemets is not read for spelling"; else bad "guillemets were scanned: $(pcheck 2>&1)"; fi
# shellcheck disable=SC2016 # literal markdown backticks, not command substitution
printf 'The `colour` value.\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null; then ok "text in backticks is not read for spelling"; else bad "backticks were scanned: $(pcheck 2>&1)"; fi
printf -- '---\nproducts:\n  - Analyse & Recommend\n---\n\nFine prose.\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null; then ok "frontmatter is not read for spelling"; else bad "frontmatter was scanned: $(pcheck 2>&1)"; fi
printf -- '---\nk: v\n---\n\nThe colour of it, and «a name».\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'docs/kept/a.md:5: colour'; then ok "prose after frontmatter and a quote is still read"; else bad "prose beside a quote was missed: $out"; fi

printf '# Title—dash\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'docs/kept/a.md:1: closed em-dash'; then ok "a closed dash in an H1 is still caught"; else bad "an H1 dash was skipped: $out"; fi
printf 'x «a—b» y\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'docs/kept/a.md:1: closed em-dash'; then ok "a closed dash in guillemets is still caught"; else bad "a guillemet dash was skipped: $out"; fi
printf -- '---\nk: a—b\n---\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'docs/kept/a.md:2: closed em-dash'; then ok "a closed dash in frontmatter is still caught"; else bad "a frontmatter dash was skipped: $out"; fi
printf '# Verlustanalyse\n\n# colour\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'docs/kept/a.md:3: colour'; then ok "only the first H1 is exempt"; else bad "a second H1 was skipped: $out"; fi
printf '«X»colour\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'docs/kept/a.md:1: colour'; then ok "text right after a closing guillemet is still read"; else bad "the cut ate the text after a guillemet: $out"; fi
printf 'The “Analyse & Recommend” feature.\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null; then ok "curly double quotes are not read for spelling"; else bad "curly quotes were scanned: $(pcheck 2>&1)"; fi
printf 'The “name” and colour.\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'docs/kept/a.md:1: colour'; then ok "prose outside curly quotes is still read"; else bad "prose beside curly quotes was missed: $out"; fi
# shellcheck disable=SC2016 # a literal dollar sign in a key
printf -- '---\n"@id": x\n$schema: y\n---\nThe colour.\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'docs/kept/a.md:5: colour' && ! echo "$out" | grep -q ':[23]:'; then ok "frontmatter keys with @ and \$ stay in the frontmatter"; else bad "an @ or \$ key ended the frontmatter: $out"; fi
printf '\357\273\277---\nname: Verlustanalyse initialisieren\n---\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null; then ok "a byte order mark does not hide the frontmatter"; else bad "a BOM hid the frontmatter: $(pcheck 2>&1)"; fi
printf -- '---\ntags:\n- Analyse & Recommend\n---\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null; then ok "a column-0 list item stays in the frontmatter"; else bad "a column-0 item ended the frontmatter: $(pcheck 2>&1)"; fi
printf -- '---\n# note\nname: Verlustanalyse initialisieren\n---\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null; then ok "a YAML comment stays in the frontmatter"; else bad "a comment ended the frontmatter: $(pcheck 2>&1)"; fi
printf -- '---\nk: v\n\nThe colour of it.\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'docs/kept/a.md:4: colour'; then ok "an unclosed frontmatter does not hide the page"; else bad "an unclosed frontmatter hid the page: $out"; fi

# shellcheck disable=SC2016 # literal markdown backticks, not command substitution
printf '```\ncolour inside a fence\n```\n\nand `colour` inline.\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null; then ok "fenced and inline code are not prose"; else bad "code was scanned as prose: $(pcheck 2>&1)"; fi

# An address is fixed by the site it points to, so a stem in a URL is not prose; the words
# around it, and a Markdown link's text, still are.
printf '| Gabler | https://wirtschaftslexikon.gabler.de/definition/stab-linienorganisation-45349 |\n\nSee <https://example.org/organisation>.\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null; then ok "a stem inside a URL is not prose"; else bad "a URL was scanned as prose: $(pcheck 2>&1)"; fi
printf 'The colour of https://example.org/organisation.\n[the organisation](https://example.org/x)\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'docs/kept/a.md:1: colour$' && echo "$out" | grep -q 'docs/kept/a.md:2: organisa$'
then ok "the line's own words and a link's text are still read beside a URL"
else bad "a stem beside a URL or in a link's text was missed: $out"
fi

printf 'A closed—dash.\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'docs/kept/a.md:1: closed em-dash'; then ok "a closed em-dash is named"; else bad "a closed em-dash was missed: $out"; fi
printf 'A spaced — dash.\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null; then ok "a spaced em-dash passes"; else bad "a spaced em-dash failed: $(pcheck 2>&1)"; fi

printf 'The colour in a vendored file.\n' > "$P/vendored/v.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'vendored/v.md'; then ok "without exclude, every folder is scanned"; else bad "a folder was skipped with no exclude: $out"; fi
printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0", "exclude": ["vendored", "docs/superpowers"] }\n' > "$P/conventions.json"
if pcheck > /dev/null; then ok "an excluded folder is not read"; else bad "an excluded folder was read: $(pcheck 2>&1)"; fi

mkdir -p "$P/my folder" "$P/colour-folder"
printf 'The colour in a folder with a space.\n' > "$P/my folder/v.md"
printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0", "exclude": ["vendored", "docs/superpowers", "my folder"] }\n' > "$P/conventions.json"
if pcheck > /dev/null; then ok "an exclude entry with a space in it is honored"; else bad "an exclude entry with a space was not honored: $(pcheck 2>&1)"; fi

printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0", "exclude": ["vendored", "docs/superpowers", "my folder/"] }\n' > "$P/conventions.json"
if pcheck > /dev/null; then ok "an exclude entry with a trailing slash is honored"; else bad "an exclude entry with a trailing slash was not honored: $(pcheck 2>&1)"; fi

printf '```\nunclosed fence\nThe colour of it is grey.\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q 'docs/kept/a.md:3: unclosed code fence'; then ok "an unclosed fence is reported instead of silently dropped"; else bad "an unclosed fence was not reported: $out"; fi
printf 'A spaced — dash.\n' > "$P/docs/kept/a.md"

printf 'This is fine and correct.\n' > "$P/colour-folder/notes.md"
if pcheck > /dev/null; then ok "a stem in the file's path is not mistaken for a stem in its prose"; else bad "a stem in the file's path was wrongly flagged: $(pcheck 2>&1)"; fi

# a stem anchored on an American word does not fire, and the British forms still do
printf 'An organism is an optimist about initialisms.\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null; then ok "American words that contain a stem are not hits"; else bad "an American word was wrongly flagged: $(pcheck 2>&1)"; fi
printf 'The organisation meets today.\nThe result is optimised.\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q ':1: organisa$' && echo "$out" | grep -q ':2: optimise$'
then ok "the British forms of those stems are still caught"
else bad "a British form was missed: $out"
fi

# the reported word drops a trailing non-letter
printf 'It is grey today.\nMind the kerb.\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
if echo "$out" | grep -q ':1: grey$' && echo "$out" | grep -q ':2: kerb$'
then ok "a trailing non-letter is stripped from the reported word"
else bad "the reported word kept its trailing punctuation: $out"
fi

# a CRLF line ending is not mistaken for a non-space neighbor of a spaced em-dash
printf 'A trailing dash —\r\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null
then ok "a spaced em-dash before a CRLF line ending passes"
else bad "a CRLF line ending after a spaced em-dash was wrongly flagged: $(pcheck 2>&1)"
fi
printf 'A spaced — dash.\n' > "$P/docs/kept/a.md"

# an empty scan is an error, not a silent green
out=$(CONVENTIONS_ROOT="$TMP/nowhere" sh "$HERE/conventions/conventions-check" 2>&1 || true)
if echo "$out" | grep -q 'no Markdown file was scanned under'
then ok "an empty scan is not silently green"
else bad "an empty scan was not caught: $out"
fi

printf 'A generalist with realism, emphasis, criticism, synthesis and a paralysis; the meter and the specialist.\n' > "$P/docs/kept/a.md"
if pcheck > /dev/null; then ok "American words that begin like an -ise stem are not hits"; else bad "an American word tripped an -ise stem: $(pcheck 2>&1)"; fi
printf 'They generalise.\nIt authorised.\nIt materialised.\nIt synthesised.\nIt modelled.\nThe harbour.\nIn metres.\n' > "$P/docs/kept/a.md"
out=$(pcheck 2>&1 || true)
for w in generalise authorised materialised synthesised modelled harbour metres; do
  if echo "$out" | grep -q ": $w"; then ok "$w is a hit"; else bad "$w was not a hit: $out"; fi
done
printf '# clean\n' > "$P/docs/kept/a.md"

if [ -x "$HERE/conventions/conventions-check" ]; then ok "conventions-check is executable"; else bad "conventions-check is not executable"; fi
if grep -q 'conventions-check' "$HERE/conventions/conventions-sync"; then ok "the sync script vendors conventions-check"; else bad "the sync script does not vendor conventions-check"; fi

# a folder git ignores is not prose the job can see, so the prose check does not read it either
GI=$TMP/prose-ignored
mkdir -p "$GI/scratch"
printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0" }\n' > "$GI/conventions.json"
printf '# kept\n\nA spaced — dash.\n' > "$GI/README.md"
printf 'The colour of it.\n' > "$GI/scratch/s.md"
gicheck() { CONVENTIONS_ROOT="$GI" sh "$HERE/conventions/conventions-check"; }
out=$(gicheck 2>&1 || true)
if echo "$out" | grep -q 'scratch/s.md:1: colour'
then ok "outside a repository the prose walk is unchanged"
else bad "the prose walk skipped a folder where there is no repository: $out"
fi
(cd "$GI" && git init -q && printf 'scratch/\n' > .gitignore) > /dev/null 2>&1
if gicheck > /dev/null 2>&1
then ok "the prose check does not read a folder git ignores"
else bad "the prose check read a folder git ignores: $(gicheck 2>&1)"
fi

# --- conventions-check: Dependabot leaves the family's pins alone ---------------------------
# A member with a dependabot.yml, a list of two family repositories, and one pin of each kind the
# check reads. Each case rewrites dependabot.yml and asserts the hits, so the pins stay put and
# only what Dependabot is told changes.
D=$TMP/dependabot
mkdir -p "$D/conventions" "$D/.github/workflows" "$D/infra" "$D/chat"
dcheck() { (cd "$D" && CONVENTIONS_REPO=x/y sh "$HERE/conventions/conventions-check"); }
printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0" }\n' > "$D/conventions.json"
printf '# Some member\n\nIts own text.\n' > "$D/README.md"
cat > "$D/conventions/REPOSITORIES.md" <<'EOF'
| Repository | Title | Purpose | Default branch | Local path |
|---|---|---|---|---|
| robertblust/conventions | Robert Blust — Conventions | conventions | main | ~/git/robertblust/conventions |
| companygraph/mcp-server | CompanyGraph — MCP Server | the server | main | ~/git/companygraph/mcp-server |
EOF
cat > "$D/.github/workflows/conventions.yml" <<'EOF'
jobs:
  conventions:
    # uses: robertblust/conventions/.github/workflows/check.yml@v0.0.1 is a comment, not a pin
    uses: robertblust/conventions/.github/workflows/check.yml@v1.0.0
  build:
    steps:
      - uses: actions/checkout@v7
EOF
printf '{ "devDependencies": { "companygraph-mcp-server": "github:companygraph/mcp-server#v0.58.0", "other": "github:someone/else#v1" } }\n' > "$D/package.json"
printf '{ "dependencies": { "companygraph-mcp-server": "github:companygraph/mcp-server#v0.58.0" } }\n' > "$D/chat/package.json"
printf 'module "server" {\n  source = "git::https://github.com/companygraph/mcp-server.git//deploy/google/terraform?ref=v0.58.0"\n}\n' > "$D/infra/main.tf"

rm -f "$D/.github/dependabot.yml"
if dcheck > /dev/null; then ok "a member without dependabot.yml is not asked about it"; else bad "a member without dependabot.yml failed: $(dcheck 2>&1)"; fi

cat > "$D/.github/dependabot.yml" <<'EOF'
version: 2
updates:
  - package-ecosystem: "github-actions"
    directory: "/"
  - package-ecosystem: "npm"
    directory: "/"
  - package-ecosystem: "terraform"
    directory: "/infra"
EOF
out=$(dcheck 2>&1 || true)
if echo "$out" | grep -q 'the github-actions block for / watches robertblust/conventions/.github/workflows/check.yml (.github/workflows/conventions.yml:4), a family pin the resync moves; add  - dependency-name: "\*robertblust/conventions\*"  to its ignore'
then ok "an unignored conventions workflow is named with its line and the entry to add"
else bad "the conventions workflow was not named: $out"
fi
if echo "$out" | grep -q 'the npm block for / watches companygraph-mcp-server (package.json:1)' && echo "$out" | grep -q 'the terraform block for /infra watches https://github.com/companygraph/mcp-server.git//deploy/google/terraform (infra/main.tf:2)'
then ok "a family package and a family module are named in the blocks that watch them"
else bad "the npm or terraform pin was not named: $out"
fi
if [ "$(echo "$out" | grep -c '^✗ .github/dependabot.yml')" -eq 3 ]
then ok "a comment, an action outside the family, a package outside it and a manifest no block watches are no hits"
else bad "expected three hits, got: $out"
fi

cat > "$D/.github/dependabot.yml" <<'EOF'
version: 2
updates:
  - package-ecosystem: "github-actions"
    directory: "/"
    ignore:
      - dependency-name: "*robertblust/conventions*"
  - package-ecosystem: npm
    directories:
      - "/"
      - "/chat"
    ignore:
      - dependency-name: "companygraph-mcp-server"
  - package-ecosystem: "terraform"
    directory: "/infra/"
    ignore:
      - dependency-name: '*companygraph/mcp-server*'  # every path of the server
EOF
if dcheck > /dev/null
then ok "globs, an exact name, a directories list, a trailing slash and a comment after a value all cover their pins"
else bad "an ignored set of pins still failed: $(dcheck 2>&1)"
fi

sed -i.bak 's#"companygraph-mcp-server"#"companygraph-meta-model"#' "$D/.github/dependabot.yml" && rm -f "$D/.github/dependabot.yml.bak"
out=$(dcheck 2>&1 || true)
if echo "$out" | grep -q 'the npm block for /chat watches companygraph-mcp-server (chat/package.json:1)' && echo "$out" | grep -q 'the npm block for / watches companygraph-mcp-server'
then ok "an ignore that names another package covers nothing, in every directory of its block"
else bad "a wrong ignore was taken for the right one: $out"
fi

# A family package taken from npm by its exact version is a family pin too, under its scoped
# name; a scoped package outside the family is not.
printf '{ "dependencies": { "@companygraph/mcp-server": "0.58.0", "@types/node": "22.20.5" } }\n' > "$D/package.json"
out=$(dcheck 2>&1 || true)
if echo "$out" | grep -q 'the npm block for / watches @companygraph/mcp-server (package.json:1), a family pin the resync moves; add  - dependency-name: "@companygraph/mcp-server"  to its ignore' && ! echo "$out" | grep -q 'watches @types/node'
then ok "a family package pinned by its npm version is a family pin, and a scoped package outside the family is not"
else bad "@companygraph/mcp-server was not held, or @types/node was: $out"
fi

# The tools a conventions release pins are family pins wherever a package.json declares them, and
# the check's list is the one conventions-format runs, so the two cannot name different tools.
printf '{ "devDependencies": { "markdownlint-cli2": "0.23.2", "typescript": "7.0.2" } }\n' > "$D/package.json"
out=$(dcheck 2>&1 || true)
if echo "$out" | grep -q 'the npm block for / watches markdownlint-cli2 (package.json:1), a family pin the resync moves; add  - dependency-name: "markdownlint-cli2"  to its ignore' && ! echo "$out" | grep -q 'watches typescript'
then ok "a declared tool the conventions pin is a family pin, and another devDependency is not"
else bad "markdownlint-cli2 was not held, or typescript was: $out"
fi
sed -i.bak 's#"companygraph-meta-model"#"markdownlint-cli2"#' "$D/.github/dependabot.yml" && rm -f "$D/.github/dependabot.yml.bak"
out=$(dcheck 2>&1 || true)
if ! echo "$out" | grep -q 'watches markdownlint-cli2'
then ok "an ignored tool is covered"
else bad "an ignored tool was still named: $out"
fi
tools=$(sed -n 's/^TOOLS="\(.*\)"$/\1/p' "$HERE/conventions/conventions-check")
# shellcheck disable=SC2016 # $VERSION is the literal text of conventions-format's npx line
ran=$(sed -n 's/.*npx --yes "\([^@"]*\)@\$VERSION".*/\1/p' "$HERE/conventions/conventions-format" | sort -u | tr '\n' ' ' | sed 's/ $//')
if [ -n "$tools" ] && [ "$tools" = "$ran" ]
then ok "the check's pinned tools are the ones conventions-format runs: $tools"
else bad "the check pins \"$tools\" and conventions-format runs \"$ran\""
fi

# --- conventions-check: the README title -----------------------------------------------------
# A fixture, not a clone: CONVENTIONS_REPO is what a tree with no remote and no runner uses to
# say which row is its own. The table here is two rows of the real shape, one ordinary member
# and one site, because the site is the case that must need no clause in the check.
T=$TMP/title
mkdir -p "$T/conventions"
tcheck() { (cd "$T" && CONVENTIONS_REPO="$1" sh "$HERE/conventions/conventions-check"); }
printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0" }\n' > "$T/conventions.json"
cat > "$T/conventions/REPOSITORIES.md" <<'EOF'
# Repositories

| Repository | Title | Purpose | Default branch | Local path |
|---|---|---|---|---|
| robertblust/design | Robert Blust — Design | the design system | main | ~/git/robertblust/design |
| robertblust/robertblust.github.io | blust.ch | the profile page | main | ~/git/robertblust/robertblust.github.io |
EOF

printf '# Robert Blust — Design\n\nThe design system.\n' > "$T/README.md"
if tcheck robertblust/design > /dev/null
then ok "a README whose title is its row passes"
else bad "a matching title failed: $(tcheck robertblust/design 2>&1)"
fi

printf '# @robertblust/design\n\nThe design system.\n' > "$T/README.md"
out=$(tcheck robertblust/design 2>&1 || true)
if echo "$out" | grep -q 'README.md:1: first line is "# @robertblust/design", REPOSITORIES.md asks for "# Robert Blust — Design"'
then ok "a wrong title names what was found and what the row asks for"
else bad "a wrong title was not named: $out"
fi

printf 'Robert Blust — Design\n\nNo H1 at all.\n' > "$T/README.md"
out=$(tcheck robertblust/design 2>&1 || true)
if echo "$out" | grep -q 'first line is "Robert Blust — Design", REPOSITORIES.md asks for "# Robert Blust — Design"'
then ok "a first line that is not an H1 is told apart from the title it resembles"
else bad "a missing H1 was not distinguished: $out"
fi

printf '# blust.ch\n\nThe profile page.\n' > "$T/README.md"
if tcheck robertblust/robertblust.github.io > /dev/null
then ok "a site's row is its domain and needs no clause in the check"
else bad "a site row failed: $(tcheck robertblust/robertblust.github.io 2>&1)"
fi

printf '# Robert Blust — Design\n\nThe design system.\n' > "$T/README.md"
out=$(tcheck robertblust/somewhere-else 2>&1 || true)
if echo "$out" | grep -q 'robertblust/somewhere-else is not in REPOSITORIES.md'
then ok "a repository outside the family is not held to the list"
else bad "a repository outside the family was held to the list: $out"
fi

out=$( (cd "$T" && unset CONVENTIONS_REPO GITHUB_REPOSITORY; sh "$HERE/conventions/conventions-check") 2>&1 || true)
if echo "$out" | grep -q 'no repository identity here'
then ok "a tree with no identity passes with a line saying why"
else bad "a tree with no identity did not pass quietly: $out"
fi

mv "$T/conventions/REPOSITORIES.md" "$T/conventions/REPOSITORIES.md.away"
out=$(tcheck robertblust/design 2>&1 || true)
if echo "$out" | grep -q 'no conventions/REPOSITORIES.md here'
then ok "a tree that has not vendored the list passes with a line saying why"
else bad "a tree without the list did not pass quietly: $out"
fi
mv "$T/conventions/REPOSITORIES.md.away" "$T/conventions/REPOSITORIES.md"

# --- conventions-format: the one Markdown form ---------------------------------------------
# These run the real tool through npx, so they need Node 22 or later and, the first time, a
# network; CI has both. A machine without npx fails here rather than passing unseen.
F=$TMP/form
mkdir -p "$F/conventions" "$F/docs" "$F/vendored" "$F/node_modules/pkg" "$F/.claude/agents"
cp "$HERE/.markdownlint-cli2.jsonc" "$F/"
cp "$HERE/conventions/markdown-rules.cjs" "$F/conventions/"
printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0", "exclude": ["vendored"] }\n' > "$F/conventions.json"
fcheck() { CONVENTIONS_ROOT="$F" sh "$HERE/conventions/conventions-format" "$@"; }
# The table the way an editor that lines columns up writes it, alignment colons included, and
# the same table in the family's form.
cat > "$TMP/padded.md" <<'EOF'
# B

| Field     | Type | Count |
|:--------- | ---- | ----: |
| `a`       | text |     1 |
EOF
cat > "$TMP/compact.md" <<'EOF'
# B

| Field | Type | Count |
| :--- | --- | ---: |
| `a` | text | 1 |
EOF
if ! command -v npx > /dev/null 2>&1; then
  bad "npx is not on the PATH, so the Markdown form was not tested"
else
  cat > "$F/docs/a.md" <<'EOF'
# A

| Field | Type |
| --- | --- |
| `a` | text |

Some *em* and **strong**.

- one
- two
EOF
  if fcheck > /dev/null 2>&1; then ok "a file in the form passes"; else bad "a file in the form failed: $(fcheck 2>&1)"; fi

  cp "$TMP/padded.md" "$F/docs/b [draft].md"
  out=$(fcheck 2>&1 || true)
  if echo "$out" | grep -q 'docs/b \[draft\].md:3: MD060/table-column-style' && echo "$out" | grep -q 'docs/b \[draft\].md:4: table-delimiter-row'
  then ok "a padded table is named by line and rule, in a file whose name has brackets"
  else bad "a padded table was not named: $out"
  fi
  if fcheck fix > /dev/null 2>&1 && cmp -s "$F/docs/b [draft].md" "$TMP/compact.md"
  then ok "fix writes the compact table, delimiter row and alignment colons included"
  else bad "fix did not write the compact table: $(cat "$F/docs/b [draft].md")"
  fi

  # A heading, a list and a fence crowded against their neighbors, which fix opens up. Written
  # as one file because the three rules meet in ordinary prose exactly like this.
  # shellcheck disable=SC2016 # literal markdown backticks, not command substitution
  printf '# D\n## Crowded\nLead-in:\n- one\n- two\n\nAfter.\n```sh\necho hi\n```\n' > "$F/docs/d.md"
  out=$(fcheck 2>&1 || true)
  if echo "$out" | grep -q 'docs/d.md:2: MD022' && echo "$out" | grep -q 'docs/d.md:4: MD032' && echo "$out" | grep -q 'docs/d.md:8: MD031'
  then ok "a crowded heading, list and fence are each named by line and rule"
  else bad "the structural rules did not fire: $out"
  fi
  # shellcheck disable=SC2016 # literal markdown backticks, not command substitution
  if fcheck fix > /dev/null 2>&1 && [ "$(cat "$F/docs/d.md")" = "$(printf '# D\n\n## Crowded\n\nLead-in:\n\n- one\n- two\n\nAfter.\n\n```sh\necho hi\n```')" ]
  then ok "fix opens up a crowded heading, list and fence in one run"
  else bad "fix did not open them up: $(cat "$F/docs/d.md")"
  fi
  rm "$F/docs/d.md"

  # A paragraph is one line, and the three blocks whose breaks are content keep theirs: a
  # blockquote, a list item and a paragraph carrying a hard break. Written as one file because a
  # rule that joined any of them would be found only by a fixture that holds all four together.
  printf '# E\n\nA paragraph that\nspans three\nsource lines.\n\n> A tagline that\n> wraps.\n\n- An item that\n  continues.\n\nA hard break  \nkeeps its line.\n' > "$F/docs/e.md"
  out=$(fcheck 2>&1 || true)
  if echo "$out" | grep -q 'docs/e.md:3: paragraph-on-one-line' && ! echo "$out" | grep -q 'docs/e.md:7\|docs/e.md:10\|docs/e.md:13'
  then ok "a wrapped paragraph is named, and the blockquote, list item and hard break are not"
  else bad "the paragraph rule did not fire as it should: $out"
  fi
  if fcheck fix > /dev/null 2>&1 &&
     [ "$(cat "$F/docs/e.md")" = "$(printf '# E\n\nA paragraph that spans three source lines.\n\n> A tagline that\n> wraps.\n\n- An item that\n  continues.\n\nA hard break  \nkeeps its line.')" ]
  then ok "fix joins the paragraph and leaves the other three as they were"
  else bad "fix did not join the paragraph cleanly: $(cat "$F/docs/e.md")"
  fi
  rm "$F/docs/e.md"

  # markdownlint blanks the inside of an HTML comment in the lines it hands a rule, so that no
  # rule fires on what a writer commented out. A fix built from those lines writes the dots back
  # as the text, which is how the conventions block in a spec lost its words once.
  # shellcheck disable=SC2016 # literal markdown backticks, not command substitution
  printf '# F\n\nThe block is `<!-- conventions - vN -->` and it\nspans two lines.\n' > "$F/docs/f.md"
  # shellcheck disable=SC2016 # literal markdown backticks, not command substitution
  if fcheck fix > /dev/null 2>&1 &&
     [ "$(cat "$F/docs/f.md")" = "$(printf '# F\n\nThe block is `<!-- conventions - vN -->` and it spans two lines.')" ]
  then ok "joining a paragraph keeps the text inside an HTML comment"
  else bad "the comment text did not survive the join: $(cat "$F/docs/f.md")"
  fi
  rm "$F/docs/f.md"

  # Every rule of the form is one the tool can write. The fixture is this repository's own
  # Markdown, because it exercises far more of the rule set than anything written for a test: a
  # rule that can only report leaves its hits standing after fix, and check then fails. A
  # fixture that violates nothing would pass whatever the rule set said, which is the trap.
  W=$TMP/whole
  mkdir -p "$W"
  # The repository's own files, tracked or about to be, and not what git ignores: a worktree's
  # plan scratch or an editor's settings are nobody's Markdown to hold to the form.
  (cd "$HERE" && git ls-files -z --cached --others --exclude-standard | xargs -0 tar -cf -) | (cd "$W" && tar -xf -)
  if CONVENTIONS_ROOT="$W" sh "$HERE/conventions/conventions-format" fix > /dev/null 2>&1 &&
     CONVENTIONS_ROOT="$W" sh "$HERE/conventions/conventions-format" > /dev/null 2>&1
  then ok "fix settles this repository's own Markdown, so no rule of the form only reports"
  else bad "fix left hits standing over this repository: $(CONVENTIONS_ROOT="$W" sh "$HERE/conventions/conventions-format" 2>&1 | tail -3)"
  fi
  rewrote=$(cd "$HERE" && git ls-files --cached --others --exclude-standard | while IFS= read -r f; do cmp -s "$f" "$W/$f" || echo "$f"; done)
  if [ -z "$rewrote" ]
  then ok "and it rewrote nothing, so this repository is already in the form it ships"
  else bad "fix rewrote this repository: $(printf '%s\n' "$rewrote" | head -3)"
  fi

  printf '# C\n\n* a list in stars and _emphasis_ in underscores\n' > "$F/docs/c.md"
  if fcheck fix > /dev/null 2>&1 && [ "$(cat "$F/docs/c.md")" = "$(printf '# C\n\n- a list in stars and *emphasis* in underscores')" ]
  then ok "fix writes dashes for a list and asterisks for emphasis"
  else bad "fix did not write dashes and asterisks: $(cat "$F/docs/c.md")"
  fi

  # The files go to the tool in batches. Batches of a few bytes put each file in one of its own,
  # and the hits of every batch are reported, not only the last one's.
  mkdir -p "$F/batch"
  cp "$TMP/padded.md" "$F/batch/a.md"
  cp "$TMP/compact.md" "$F/batch/b.md"
  cp "$TMP/padded.md" "$F/batch/c.md"
  out=$(CONVENTIONS_FORMAT_BATCH=40 fcheck 2>&1 || true)
  if echo "$out" | grep -q 'batch/a.md:4' && echo "$out" | grep -q 'batch/c.md:4' && ! echo "$out" | grep -q 'batch/b.md' && ! echo "$out" | grep -q 'did not run'
  then ok "each batch's hits are reported, the first and the last batch's alike"
  else bad "a batch's hits went missing: $out"
  fi
  rm -r "$F/batch"

  # Paths that add up to more than 128 KiB, which Linux refuses as one string, so the tool never
  # started when the paths went to it at once (a model of 2,362 pages, Dec 16, 2026). In batches it runs.
  # The limit is Linux's, so on macOS this passed before as well; CI's runner is the proof.
  mkdir -p "$F/many"
  long=a-page-whose-name-is-as-long-as-a-decision-s-title-in-a-mental-model-written-out-in-plain-words
  i=0
  while [ "$i" -lt 1500 ]; do
    printf '# Page\n' > "$F/many/$long-$i.md"
    i=$((i + 1))
  done
  if out=$(fcheck 2>&1); then ok "Markdown paths over 128 KiB are formatted, in batches"
  else bad "paths over 128 KiB were not formatted: $(echo "$out" | tail -3)"
  fi
  rm -r "$F/many"

  cp "$TMP/padded.md" "$F/vendored/v.md"
  cp "$TMP/padded.md" "$F/node_modules/pkg/README.md"
  if fcheck > /dev/null 2>&1; then ok "an excluded folder and node_modules are not read"; else bad "an excluded folder or node_modules was read: $(fcheck 2>&1)"; fi

  # format-exclude is the form's own list: where it is named it replaces exclude, so a folder the
  # prose check skips is formatted, and an empty list formats everything but node_modules.
  mkdir -p "$F/specs"
  cp "$TMP/padded.md" "$F/specs/s.md"
  printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0", "exclude": ["vendored", "specs"], "format-exclude": ["vendored"] }\n' > "$F/conventions.json"
  out=$(fcheck 2>&1 || true)
  if echo "$out" | grep -q 'specs/s.md:3' && ! echo "$out" | grep -q 'vendored/v.md'
  then ok "format-exclude replaces exclude: a folder only the prose check skips is formatted"
  else bad "format-exclude did not replace exclude: $out"
  fi
  printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0", "exclude": ["vendored"], "format-exclude": [] }\n' > "$F/conventions.json"
  out=$(fcheck 2>&1 || true)
  if echo "$out" | grep -q 'vendored/v.md:3' && ! echo "$out" | grep -q 'node_modules'
  then ok "an empty format-exclude formats every folder but node_modules"
  else bad "an empty format-exclude still skipped a folder: $out"
  fi
  rm -r "$F/specs"
  printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0", "exclude": ["vendored"] }\n' > "$F/conventions.json"

  cp "$TMP/padded.md" "$F/.claude/agents/w.md"
  out=$(fcheck 2>&1 || true)
  if echo "$out" | grep -q '.claude/agents/w.md:4'; then ok "a folder whose name starts with a dot is read"; else bad "a dot folder was skipped: $out"; fi
  rm "$F/.claude/agents/w.md"

  # What git ignores is scratch the shared job never sees, since it checks out tracked files
  # only; a local run that failed on it would fail where the job is green. The same fixture
  # before git init proves the walk is unchanged where there is no repository.
  G=$TMP/ignored
  mkdir -p "$G/conventions" "$G/scratch"
  cp "$HERE/.markdownlint-cli2.jsonc" "$G/"
  cp "$HERE/conventions/markdown-rules.cjs" "$G/conventions/"
  printf '{ "repo": "robertblust/conventions", "tag": "v1.0.0" }\n' > "$G/conventions.json"
  printf 'scratch/\n' > "$G/.gitignore"
  printf '# G\n' > "$G/keep.md"
  cp "$TMP/padded.md" "$G/scratch/s.md"
  gcheck() { CONVENTIONS_ROOT="$G" sh "$HERE/conventions/conventions-format"; }
  out=$(gcheck 2>&1 || true)
  if echo "$out" | grep -q 'scratch/s.md:3'
  then ok "outside a repository the walk is unchanged and an untracked folder is formatted"
  else bad "a folder was skipped where there is no repository to ignore it: $out"
  fi
  (cd "$G" && git init -q) > /dev/null 2>&1
  if gcheck > /dev/null 2>&1
  then ok "a folder git ignores is not formatted"
  else bad "a folder git ignores was formatted: $(gcheck 2>&1)"
  fi

  rm "$F/.markdownlint-cli2.jsonc"
  out=$(fcheck 2>&1 || true)
  if echo "$out" | grep -q 'no .markdownlint-cli2.jsonc'; then ok "a member without the rules is told to sync"; else bad "missing rules were not reported: $out"; fi
fi

# The drawing of what pins what covers the table: every repository listed is a node, named
# organization/label by the subgraph it sits in, or is named in the paragraph after the drawing.
undrawn() {
  awk '
    /^\| [^ ]+\/[^ ]+ \|/ { listed[++n] = $2 }
    /^```mermaid$/ { drawing = 1; next }
    drawing && /^```$/ { drawing = 0; after = 1; next }
    drawing && /^ *subgraph / { org = $2 }
    drawing && /^ *end$/ { org = "" }
    drawing && org != "" && match($0, /\[[^]]+\]/) { drawn[org "/" substr($0, RSTART + 1, RLENGTH - 2)] = 1 }
    after && NF { note = $0; after = 0 }
    END { for (i = 1; i <= n; i++) if (!(listed[i] in drawn) && index(note, "`" listed[i] "`") == 0) print listed[i] }
  ' "$1"
}
missing=$(undrawn "$HERE/conventions/REPOSITORIES.md")
if [ -z "$missing" ]; then ok "every repository in REPOSITORIES.md is drawn or named as left out"
else bad "REPOSITORIES.md lists and neither draws nor names: $missing"
fi
awk '/^\| robertblust\/conventions \|/ { print; print "| robertblust/new-member | x | x | main | x |"; next } { print }' \
  "$HERE/conventions/REPOSITORIES.md" > "$TMP/REPOSITORIES.md"
if [ "$(undrawn "$TMP/REPOSITORIES.md")" = "robertblust/new-member" ]
then ok "a repository added to the table and not to the drawing is reported"
else bad "an undrawn repository was not reported: $(undrawn "$TMP/REPOSITORIES.md")"
fi

# The family report and run carry their own tests, on Node's runner.
if command -v node > /dev/null 2>&1; then
  if node --test "$HERE"/test/family/*.test.mjs > "$TMP/family.out" 2>&1
  then ok "the family report and run pass their tests"
  else bad "the family tests failed: $(tail -30 "$TMP/family.out")"
  fi
else
  bad "node is not on the path, so the family tests did not run"
fi

# the workflow's declared release and the marker version cannot drift apart
workflow_release=$(sed -n 's/^ *CONVENTIONS_RELEASE: *//p' "$HERE/.github/workflows/check.yml")
marker_version=$(sed -n '1s/.*· \(v[^ ]*\) -->.*/\1/p' "$HERE/AGENTS.md")
if [ "$workflow_release" = "$marker_version" ]
then ok "check.yml's release and AGENTS.md's marker agree on $marker_version"
else bad "check.yml declares $workflow_release, AGENTS.md's marker names $marker_version"
fi

# the check job judges a model-less member's pull request against its organization's instance
yml=$HERE/.github/workflows/check.yml
# shellcheck disable=SC2016 # literal workflow expression, not command substitution
if grep -q 'fetch-depth: 0' "$yml" && grep -q 'repository: ${{ github.repository_owner }}/mental-model' "$yml" \
  && grep -q "hashFiles('.companygraph/manifest.json') == ''" "$yml" && grep -q 'CG_INSTANCE="$PWD/.governing-instance"' "$yml" \
  && grep -q 'cd "$RUNNER_TEMP"' "$yml" && grep -q 'cd "$CG_TOP" && companygraph commits "$CG_INSTANCE" --range "$CG_RANGE"' "$yml" \
  && grep -q "require('./.governing-instance/.companygraph/manifest.json').tooling" "$yml" && ! grep -q 'COMPANYGRAPH_RELEASE' "$yml"
then ok "the check job judges a model-less member's commits against its organization's instance, at the release its manifest names, with npx started outside the checkout"; else bad "check.yml does not run the seat check for a member with no model"; fi
# a member that names its governing instance by a local path is checked by its hook alone, since
# no runner reads that path: the job reads the name as the hook does and skips both seat steps
# shellcheck disable=SC2016 # literal workflow expressions, not command substitution
if grep -q 'id: named' "$yml" && grep -qF "sed -n 's/.*\"governing-instance\" *: *\"\\([^\"]*\\)\".*/\\1/p'" "$yml" \
  && [ "$(grep -c "hashFiles('.companygraph/manifest.json') == '' && steps.named.outputs.path == ''" "$yml")" = 2 ]
then ok "the check job skips both seat steps for a member that names its governing instance"; else bad "check.yml does not skip the seat steps where conventions.json names the governing instance"; fi
named_line=$(sed -n "s/^ *named=\$(\(.*\))$/\1/p" "$yml")
named_got=$(cd "$TMP" && printf '{\n  "repo": "r",\n  "governing-instance": "/srv/x/y"\n}\n' > named.json && eval "$(printf '%s' "$named_line" | sed 's/conventions\.json/named.json/')")
if [ "$named_got" = "/srv/x/y" ]; then ok "the check job reads the named instance from a conventions.json written over several lines"; else bad "the check job read '$named_got' from a conventions.json over several lines"; fi

# this repository's own CI checks its pull requests against robertblust/mental-model too, since
# it carries no model of its own and calls ci.yml rather than the reusable check.yml
ci=$HERE/.github/workflows/ci.yml
if grep -q 'fetch-depth: 0' "$ci" && grep -q 'repository: robertblust/mental-model' "$ci" \
  && grep -q 'path: .governing-instance' "$ci" \
  && grep -q "require('./.governing-instance/.companygraph/manifest.json').tooling" "$ci" && ! grep -q 'COMPANYGRAPH_RELEASE' "$ci" \
  && grep -q "if: github.event_name == 'pull_request'$" "$ci"
then ok "ci.yml checks out robertblust/mental-model and gates the new steps on a pull request alone"
else bad "ci.yml is missing the governing-instance checkout, the release its manifest names, or its pull_request-only gate"
fi
# shellcheck disable=SC2016 # literal workflow expressions, not command substitution
if grep -q 'companygraph commits .governing-instance --range "${{ github.event.pull_request.base.sha }}..${{ github.event.pull_request.head.sha }}"' "$ci"
then ok "ci.yml runs the seat check over the pull request's own commit range"
else bad "ci.yml does not run companygraph commits over the pull request's range"
fi

if [ "$fails" -eq 0 ]; then echo "all pass"; else echo "$fails failing"; exit 1; fi
