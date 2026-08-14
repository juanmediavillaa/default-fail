# Contributing

## The one rule

**A change to a mechanism comes with a proof, or with a written reason there is none.**

**A pull request that changes enforcement behaviour without a mutation-tested proof will not be
merged.** Not "should include one" — will not be merged. That is blunt on purpose: this project's
entire argument is that an untested gate and a working gate are indistinguishable from the
outside, and a maintainer who waives that rule for a contribution has conceded the argument.

"Mutation-tested" means you broke the thing on purpose, watched your proof go **red**, restored
the file byte-identically (`diff -q` against a backup), and watched it go green again. **Put the
mutation and its result in the PR description.** A proof that has never been observed to fail has
not been shown to test anything; the repository has four recorded cases of exactly that, including
one where the proof written to catch a bug stayed green under the bug it was written for
(`PRINCIPLES.md` §4a, row 4).

Two honest exemptions, both of which must be stated in the PR rather than assumed:
- **Documentation and prose.** Not mutation-testable. Verified instead by giving the changed text
  to a fresh agent with no other context and reporting what it had to guess — that is how the
  README quickstart and `ADOPT.md` were tested.
- **A mutation you could not isolate.** Some properties are not independently killable; the
  repository ships three such cases and names them (`P26-M2`, `P37-M1`, `P38-M2`). Saying "this
  mutation also kills P01, so P37 is not independently confirmed" is an acceptable PR. Silently
  omitting it is not.

`proofs/run-all.sh` is the acceptance test. If you change enforcement behaviour and no proof
changes, one of two things is true: the behaviour was not covered, or the change did nothing.
Say which in the pull request.

**And if you are adding a rule that refuses something:** it needs a test that provokes the refusal
**and** a test that the permitted case is still permitted. One without the other is not coverage —
a rule that blocks everything passes every refusal test. `PRINCIPLES.md` §4a-i explains why this
is a standing obligation rather than advice.

## Before you open a PR

```sh
sh proofs/run-all.sh
```

Exit 0 required. `SKIPPED-harness` results are expected — those need a live agent harness and
cannot run in a shell. Do not convert one into a pass by simulating an agent.

## Adding a proof

Proofs live in `proofs/run-all.sh` as self-contained blocks with an id (`P01`, `P02`, …). A new
proof must:

1. **build its own fixture** — `mkfixture` gives you a fresh throwaway repo. A proof that depends
   on another proof's leftovers is not testing what it says it is.
2. **assert on output, not just on an exit code.** `[ $? -ne 0 ]` cannot tell "the hook refused
   the commit" from "git could not find an author identity". That exact confusion is documented
   in `ADOPT.md` §5 Stage 4 because it happened.
3. **fail when the thing it tests is broken.** Verify this by breaking it on purpose and watching
   the proof go red. A proof that has never failed has not been shown to work — that is the whole
   argument of this repository, and it applies to the proofs too.

## Style

- POSIX `sh`. No bashisms — see the portability table in `LIMITS.md` for what is already ruled
  out and why.
- `sed -i.bak`, never bare `sed -i` (GNU-only).
- New shell must pass `sh -n`.

## Documentation

`LIMITS.md` is not a disclaimer section — it is where a real constraint goes when it is cheaper
to state than to fix. Adding an honest entry there is a contribution. Removing one because it
reads badly is not.

If you find a gate that passes when it should fail, that is the most valuable possible report.
Open an issue with the reproduction; it belongs in `FINDINGS.md` whether or not it gets fixed.
