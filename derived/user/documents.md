# Choose a primary document or the complete submission

Can I retrieve the complete filing when its primary filename is blank?

[CLIENT-10.r1](../developer/CLIENT-10.r1.md) · [CLIENT-12.r1](../developer/CLIENT-12.r1.md) · [CLIENT-06.r1](../developer/CLIENT-06.r1.md) · [USE-02](../developer/USE-02.md)

## What to expect

Yes. `readPrimaryDocument` returns `Right Nothing` without sending a GET when no URL exists. A known URL with an empty body gives `Right (Just emptyBytes)` after one GET. A 404 remains an error.

Explicit `readCompleteSubmission` reads the index then the advertised text. The 1996 fixture starts the two requests 125 ms apart. On success, use `completeFiling`, `completeUrl` and `completeBytes` on the opaque `CompleteSubmission`. Parsing the nine documents is a separate API operation. The fixture contains replacement payloads. The Hspec example below exercises this path, outside the tutorial and installed consumer.

## Reproduce from the archive root

Read offline with no tools. To run the example, use the provided source tree with GHC 9.10.3, Stack 3.11.1 and the locked LTS 24.67 dependencies already prepared. The first dependency build may need network access. The replay uses local inputs.

```sh
unset EDGAR_REPLAY_DIR
stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124
```

From `test/ReadFilingSpec.hs` in this archive

```haskell
    it "reads the blank-name 1996 filing in two paced GETs and preserves all nine documents" $ do
      row <- filing
      (html, bytes) <- fixturePair
      (client, finish) <- scripted [(index,(status200,html)), (document,(status200,bytes))]
      result <- expectRight =<< readCompleteSubmission client row
      completeFiling result `shouldBe` row
      completeUrl result `shouldBe` "https://www.sec.gov/Archives/edgar/data/829224/000088755796000023/0000887557-96-000023.txt"
      completeBytes result `shouldBe` bytes
      sub <- expectRight (Submission.parseSubmission (accession (completeFiling result)) (completeBytes result))
      map Submission.sequenceNumber (Submission.submissionDocuments sub) `shouldBe` [1..9]
      fmap Submission.documentType (Submission.selectDocument 1 sub) `shouldBe` Just "10-K"
      finish `shouldReturn` [0,125000000]
```

### Recorded result

```text
returns no document without contacting the archive for a filing with an empty primary document [✔]
returns present empty bytes for a known URL after one GET [✔]
reads the blank-name 1996 filing in two paced GETs and preserves all nine documents [✔]
propagates index cancellation before requesting the complete text (R18) [✔]
```

## What could change the result?

An index failure costs just one GET. There is no automatic fallback. The observations concern decoded bodies. They leave the size of an individual document unresolved.

Archive inputs include `test/fixtures/complete/starbucks.htm`, `test/fixtures/complete/starbucks.txt`.

[All tasks](index.md) · [Owner index](../developer/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.0` source preview. Hosting pending.
