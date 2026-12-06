# Working on sec-edgar-client

Start from the README, tutorial and owning issue. Record the observable outcome, scope, verification command and stop condition. Track portfolio work in Agora. Use an issue branch in the project worktree area. Check CI at the proposed head before squash merging.

Run `stack --system-ghc --no-install-ghc --lock-file error-on-write test --ghc-options=-Werror` locally. Keep CI offline with respect to the SEC. Exercise public usage examples directly from Hspec. Use QuickCheck for meaningful invariants. Inject a transport and clock when testing client behavior. Keep the existing API library responsible for routes and decoding. Keep credentials and identifying contact details out of fixtures and logs.

Scope ZeroShot work to a reviewed issue and acceptance criteria. Launch on the owner's instruction.
