# Selected profile dependencies

1. tutorials → sec-edgar-client · version 0.1.3.0 (`exe:edgar-tutorials depends on sec-edgar-client-0.1.3.0-inplace`)
2. sec-edgar-client → client-internal · version 0.1.3.0 (`lib depends on sec-edgar-client-0.1.3.0-inplace-client-internal`)
3. client-internal → sec-edgar-api · version 0.1.3.0 (`lib:client-internal depends on sec-edgar-api-0.1.3.0-0f0aeb251af207784aa8fdafa3016debb1ce3317aba6884ac09b6691523d8c83`)

Source · profile plan SHA-256 `85cd64d14bd813ba9a50be5200d10ae61e5c564a4f72f626c5c9dd1f0803c960`. Arrows point from the consumer to a direct dependency. These are build units. They establish no runtime service boundary.

[Return to the task](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.0` source preview. Hosting pending.
