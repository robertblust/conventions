# One security policy for the family Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every family member receives one `SECURITY.md` at its root from `conventions-sync`, held byte for byte by `check`, and a commit that only brings it in counts as a re-sync.

**Architecture:** `SECURITY.md` sits at this repository's root and joins `ROOT_FILES` in `conventions/conventions-sync`, the list that already carries `CLAUDE.md` and `.markdownlint-cli2.jsonc`; the existing loops fetch, hash and check it, so no new mechanism is written. `family/assess.mjs` gains the path in `VENDORED`.

**Tech Stack:** POSIX sh (`conventions/conventions-sync`, `test/run.sh`), Node.js ES modules with `node:test` (`family/`, `test/family/`).

**Spec:** `docs/superpowers/specs/2026-12-04-security-policy-design.md`

## Global Constraints

- The policy text is the spec's section 3. Its content is fixed: private report through the repository's Security tab, fallback `security@blust.ch`, an answer within seven days, fixes for the latest release only. Wording may change only to pass `conventions-check` and `conventions-format`.
- The text names "this repository" and no owner, because the same bytes land in all three organizations.
- No agent vendor is named in anything under `conventions/` or in `SECURITY.md`.
- Commits follow `conventions/WORKING.md`: authored by the seat, trailers `Process: Delivery`, `Phase: Implement`, and `Track: Prose` for Task 1, `Track: Code` for Tasks 2 and 3. Every body ends with a `Verified:` line.
- Nothing is pushed, merged, tagged or released by this plan. The pull request, the release, the `security@blust.ch` address and switching on private vulnerability reporting each wait for the owner's word.

## Review Focus

- **A member that already has its own `SECURITY.md`.** `sync` replaces it with the release's, as it does `CLAUDE.md`, and `check` then passes. No member has one today (read from GitHub on December 4, 2026, at the root, under `.github/` and under `docs/`). Test in Task 2.
- **A member still running an older `conventions-sync`.** Its `ROOT_FILES` lacks the new file; one `sync` must still write it, through the re-exec. Test in Task 2.
- **A member that deletes or edits the file.** `check` names it missing or differing. Test in Task 2.
- **The policy read as a member's own Markdown.** Every member's `conventions-check` and `conventions-format` read its root `SECURITY.md`, so the text must pass both. Verified in Task 1 over this checkout.
- **A member's release held back by the file.** A commit touching only `SECURITY.md` and other vendored paths must count as re-sync only. Test in Task 3.

---

### Task 1: The policy and what the README says about it

**Files:**

- Create: `SECURITY.md`
- Modify: `README.md` (the paragraph beginning "One file a member receives sits at its root")
- Modify: `AGENTS.md` (the sentence beginning "`.markdownlint-cli2.jsonc` goes the other way")

**Interfaces:**

- Produces: `SECURITY.md` at the repository root, which Task 2's tests fetch as the source.

- [ ] **Step 1: Write `SECURITY.md`** with the text of the spec's section 3, each paragraph on one line.

- [ ] **Step 2: Say it in `README.md`.** The paragraph names two files a member receives at its root and the reader of each: markdownlint-cli2 for the rule set, GitHub for `SECURITY.md`, which it shows on a repository's Security tab. It keeps the sentence that both are vendored and hashed and that `check` names a member that edits one. Written forward, no history.

- [ ] **Step 3: Say it in `AGENTS.md`.** The sentence on files that sit at the root here and at a member's root names `SECURITY.md` beside `.markdownlint-cli2.jsonc`, with its reason: GitHub reads it there.

- [ ] **Step 4: Verify**

Run: `sh conventions/conventions-format; echo $?` and `sh conventions/conventions-check; echo $?`

Expected: both print their ✓ line and `0`.

- [ ] **Step 5: Commit** as `Writer <writer@blust.ch>`, `Track: Prose`.

### Task 2: The sync hands the file out and holds it

**Files:**

- Modify: `conventions/conventions-sync` (`ROOT_FILES` and the comment above it)
- Test: `test/run.sh`

**Interfaces:**

- Consumes: `SECURITY.md` at the source root, from Task 1.
- Produces: `ROOT_FILES=".markdownlint-cli2.jsonc CLAUDE.md SECURITY.md"`.

- [ ] **Step 1: Write the failing tests in `test/run.sh`**, in the file's own `ok`/`bad` style.

Beside the existing root rule set assertions, after the first `run sync`:

```sh
if cmp -s "$MEMBER/SECURITY.md" "$HERE/SECURITY.md"
then ok "sync writes the security policy at the member's root, byte-identical"; else bad "the member's SECURITY.md is missing or differs from the source"; fi
if grep -q '"SECURITY\.md": "sha256:' "$MEMBER/conventions/manifest.json"
then ok "the manifest hashes the security policy"; else bad "the manifest does not hash SECURITY.md"; fi
```

Beside the existing edited and missing root file assertions, before the `run sync` that restores them:

```sh
printf 'our own policy\n' > "$MEMBER/SECURITY.md"
out=$(run check 2>&1 || true)
if echo "$out" | grep -q 'SECURITY.md differs'; then ok "check names a security policy a member wrote for itself"; else bad "check missed a member's own SECURITY.md: $out"; fi
rm "$MEMBER/SECURITY.md"
out=$(run check 2>&1 || true)
if echo "$out" | grep -q 'SECURITY.md is missing'; then ok "check names a missing security policy"; else bad "check missed a missing SECURITY.md: $out"; fi
```

After that restoring `run sync`, one more assertion that the member's own text is gone:

```sh
if cmp -s "$MEMBER/SECURITY.md" "$HERE/SECURITY.md"
then ok "sync replaces a member's own security policy with the release's"; else bad "sync left a member's own SECURITY.md"; fi
```

In the re-exec section, trim the older script's root list too and assert the file still arrives:

```sh
sed -i.bak 's/^ROOT_FILES="\(.*\) SECURITY\.md"$/ROOT_FILES="\1"/' "$SELFUPDATING" && rm -f "$SELFUPDATING.bak"
if grep '^ROOT_FILES=' "$SELFUPDATING" | grep -q SECURITY; then bad "the trimmed ROOT_FILES still names SECURITY.md"; fi
```

placed beside the existing `FILES` trim, and after the sync of `$UPGRADE`:

```sh
if [ -f "$UPGRADE/SECURITY.md" ]
then ok "a script that knows to re-exec writes a root file its own ROOT_FILES lacks in one sync"
else bad "SECURITY.md is still missing after one sync from a script that knows to re-exec"
fi
```

- [ ] **Step 2: Run to see them fail**

Run: `sh test/run.sh > /tmp/run.out 2>&1; echo $?; grep '^✗' /tmp/run.out`

Expected: exit `1`, and the ✗ lines are the new assertions only.

- [ ] **Step 3: Add `SECURITY.md` to `ROOT_FILES`** in `conventions/conventions-sync`, and extend the comment above the list with its reason in the comment's own voice: GitHub reads a repository's policy for reporting a vulnerability from that name and shows it on the Security tab, and one text held to the release is one that cannot drift between three owners.

- [ ] **Step 4: Run to see them pass**

Run: `sh test/run.sh > /tmp/run.out 2>&1; echo $?; tail -1 /tmp/run.out`

Expected: `0` and `all pass`.

- [ ] **Step 5: Commit** as `Implementer <implementer@blust.ch>`, `Track: Code`.

### Task 3: A commit that only brings the file in is a re-sync

**Files:**

- Modify: `family/assess.mjs` (`VENDORED` and the comment above it)
- Test: `test/family/assess.test.mjs`

**Interfaces:**

- Produces: `isVendored('SECURITY.md') === true`.

- [ ] **Step 1: Write the failing test.** In `a vendored path is one the conventions sync writes`, add `'SECURITY.md'` to the list expected `true` and `'docs/SECURITY.md'` to the list expected `false`. In `unreleased commits name each non-merge commit since the release and whether it only re-synced`, add `'SECURITY.md'` to the files of commit `s1`, whose `resyncOnly` stays `true`.

- [ ] **Step 2: Run to see it fail**

Run: `node --test test/family/assess.test.mjs; echo $?`

Expected: exit `1`, both tests named above fail.

- [ ] **Step 3: Add `'SECURITY.md'` to `VENDORED`** and name it in the comment's list of what the sync writes.

- [ ] **Step 4: Run the whole suite**

Run: `sh test/run.sh > /tmp/run.out 2>&1; echo $?; tail -1 /tmp/run.out`, then `sh conventions/conventions-format; echo $?` and `sh conventions/conventions-check; echo $?`

Expected: `0` and `all pass`; `0`; `0`.

- [ ] **Step 5: Commit** as `Implementer <implementer@blust.ch>`, `Track: Code`.

---

## After the plan, each on the owner's word

1. Push the branch and open the pull request; report the check and stop.
2. Before the release: the owner creates `security@blust.ch`, and private vulnerability reporting is switched on for the public members, so the policy names a button that is there.
3. The release, a minor: every copy of the vendored files becomes stale. Its notes say that a member's own `SECURITY.md` is replaced on sync.
4. Members take the release inside their own next pull request. The two `.github` members cover their organizations' other repositories from the moment they take it.
