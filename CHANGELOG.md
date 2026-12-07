# Development changelog

These entries describe development before the first Hackage publication.

## Unreleased

- Added recent filing and primary-document retrieval through the shared
  managed client, with typed errors and an offline filing walkthrough.

- Adopted MIT with existing attribution, added Cabal metadata and
  bounded the paired API dependency in the library, executable and tests.

## 0.1.0.0

- Added a shared managed HTTPS client for the five prepared EDGAR operations,
  including request identification, paced starts and typed failures.
- Added an offline `edgar-tutorials` executable, eight guided lessons,
  attributed response excerpts and replay tests for transport and pacing.
