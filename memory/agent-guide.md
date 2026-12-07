# Working on sec-edgar-client

Start with the [README](../README.md), the [tutorials](../manual/README.md)
and the owning issue. Record the observable outcome, scope, verification
command and stop condition. Track portfolio work in Agora. Use an issue
branch in the project worktree area. Check CI at the proposed head before
squash merging. Scope ZeroShot work to a reviewed issue and acceptance
criteria and launch on the owner's instruction.

Run `runghc ci/Verify.hs` locally. Keep CI offline with respect to the SEC.
Exercise public usage examples directly from Hspec. Use QuickCheck for
meaningful invariants and inject a transport and clock when testing client
behavior. Keep credentials and identifying contact details out of fixtures
and logs.

Put user-facing guides in `manual/`, package responsibilities in
`design/` and agent guidance in `memory/`. Keep reusable examples in
`examples/`, the tutorial executable in `app/` and verifier code in
`ci/`. See the [package boundaries](../design/architecture.md).
