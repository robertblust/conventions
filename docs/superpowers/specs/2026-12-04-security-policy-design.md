# One security policy for the family

> No family repository says how to report a vulnerability. GitHub shows "Security policy · Disabled" on each, and a finder has only a public issue to write in. This spec gives every member one `SECURITY.md`, the same text everywhere, handed out by `conventions-sync` and held by its `check`.

Status: approach decided by the owner on December 4, 2026: the file goes to every family repository through the sync. The text in section 3 and the calls in section 5 await the owner's approval.

---

## 1. Intent

A person who finds a hole in a family repository, or in a service run from one, has a private way to report it, and finds it where they look first: the repository's Security tab. The text is written once and cannot drift between the three owners.

Not in this spec: a `security.txt` on the websites, which is its own piece of work in the design repository and follows this one; code scanning; code quality findings.

It would be a failure if the three owners ended up with three texts, or if the policy pointed at a report button that is not there.

## 2. Approaches

1. **A root file from the sync, in every member (chosen).** `SECURITY.md` joins `ROOT_FILES` in `conventions-sync`, beside `CLAUDE.md` and the markdownlint rule set. Every member receives it at its root, `check` names a copy that differs or is missing, and it travels with clones and forks. It costs one word in the script and reaches a member when that member next takes a conventions release.
2. **GitHub's default file, in a `.github` repository per owner.** Three copies kept by hand, a new `robertblust/.github` repository for one file, and the sync would need a way to give a file to some members only. The file is absent from clones.
3. **A file per repository, by hand.** Drifts by construction.

The owner picked the first.

## 3. The text

One text has to read true in every member, so it names "this repository" and no owner, and one fallback address.

```markdown
# Security policy

## Reporting a vulnerability

Report a vulnerability in private, not in a public issue or pull request. On this repository's **Security** tab, choose **Report a vulnerability**; the report reaches the maintainer and nobody else.

Where that is not possible, write to <security@blust.ch>.

Say what you found, where, and how to reproduce it. You get an answer within seven days, and you are told when a fix is released.

## What is covered

The code in this repository at its latest release, and any service run from it. Earlier releases receive no fixes.
```

The builder holds this text to `WRITING.md` and the Markdown rules like any other family page, and may change its wording to pass them, not its content.

## 4. What changes

- `conventions-sync`: `SECURITY.md` joins `ROOT_FILES`, and the comment above the list says why it sits at the root: GitHub reads it there.
- `SECURITY.md` at this repository's root, which is the copy the members fetch.
- `family/assess.mjs`: `SECURITY.md` joins `VENDORED`, so a commit that only brings the file in counts as a re-sync and does not hold a member's release back as unreleased work.
- `test/run.sh` and `test/family/assess.test.mjs`: the new root file is written, hashed, named when edited or missing, and counted as vendored.
- `README.md`: the paragraph on root files names the second reason a file sits there.
- A release of this repository. Members take it inside their own next pull request, as always; no wave.

## 5. Calls made here, for the owner to correct

- **Fallback address: `security@blust.ch`, one for all three owners.** The text is identical everywhere, and the reports reach one person. The address has to exist before the release; only the owner can create it.
- **Seven days to a first answer.** A promise one person can keep through a week away.
- **Latest release only.** No member maintains an older line.
- **Private vulnerability reporting is switched on separately, on the owner's word:** once per organization for `companygraph` and `guestgraph`, and per public repository under `robertblust`. Until then the policy names a button that is missing, so it is switched on before the first member takes the release.

## 6. Left to the builder

The exact test assertions, the wording of the comment in the script and of the README sentence, and the release number.
