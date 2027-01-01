# Review records for [sec-edgar-client #79](https://github.com/black-belt-badger/sec-edgar-client/issues/79)

The historical proof, declarations and replay logs come from the local
review on 1 January 2027. For [Client #80](https://github.com/black-belt-badger/sec-edgar-client/issues/80),
`proofPlan` preserves that earlier plan digest. The current `plan` and
`build` describe the 0.1.3.1 profile with the published API. Run
`node scripts/check-views.mjs --plan` in the prepared review checkout to
check the exact plan and direct dependencies. Absolute build paths affect
the plan digest. Use the regular offline checks for a relocated checkout.
The accepted EARS revision was `126cfa27dc3a27b0d2ce706be49fad7c6a28855c`.
The earlier executable checks ran at `3d6b43b3f2b399859b4470250eef6e038c3b5654`.
Use the owning issue for the review and the [authority guide](../requirements/README.md)
for dated decisions. Historical hashes identify earlier runs only.

* `authority.tsv`, `qualified.tsv` and `obligations.tsv` preserve independent
  comparisons from the EARS review. They map source and owner to revision,
  declaration to decision, and invocation to scope and check. Clause hashes
  cover trigger, response, counterexample and limit, joined with tabs.
* `exports.tsv` is the GHC surface. `trace.tsv` records source hashes and
  constraints at the earlier check. `declarations.tsv` assigns compiler
  records to those contexts. See [the profile](../../ci/liquid/README.md)
  for exclusions. `cases.tsv` keeps family, key and reviewed selection
  together. A repeated spelling in another family cannot stand in for it.
* `tasks.json` selects runnable source regions and recorded output excerpts.
  `events.tsv` lists the observed replay path. The independently checked
  edge list in `receipt.json` limits the diagram to that path.
* `receipt.json` records prior commands with their log digests, the plan,
  the review window and the input hashes for this projection. The inputs
  include the current package descriptors and documentation. These can
  differ from the earlier proof inputs. The archive members list starts
  from the two reviewed distributions and includes the new maintained
  files. Generated members come from the renderer. The enclosing commit,
  archive hashes and final rerun logs belong in a separate review receipt.

Use the [edit map](../../.agents/HARNESS.md) from a checkout. Demonstrate
the affected case and a healthy neighbor on the new revision. Compare
fresh GHC, component, declaration, case and archive inventories both ways
before replacing snapshots or changing pins. Preserve the prior revision
and record omissions. Verify the review window against the actual date
before relying on the evidence. Reproduction checks the explicit as-of
date so a later build can reconstruct a historical view without a clock.

The [origin checker update](https://github.com/black-belt-badger/sec-edgar-client/pull/82)
changed the filing-plan diagnostic to retain the checkout path when
available. The isolated Stack checker now uses
`11232715bd78db23b829c31a31bfcd56319689dd`. The Liquid profile retains its
own locked dependency. The earlier filing-plan receipt predates the new
diagnostic. Compare the new activation record and run
`bash ci/check-filing-plan --self-test` on this revision.
