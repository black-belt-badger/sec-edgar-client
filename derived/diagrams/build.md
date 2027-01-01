# Selected profile dependencies

1. tutorials → sec-edgar-client · version 0.1.3.1 (`exe:edgar-tutorials depends on sec-edgar-client-0.1.3.1-inplace`)
2. sec-edgar-client → client-internal · version 0.1.3.1 (`lib depends on sec-edgar-client-0.1.3.1-inplace-client-internal`)
3. client-internal → sec-edgar-api · version 0.1.3.1 (`lib:client-internal depends on sec-edgar-api-0.1.3.1-dfd868807dfe331fed7b5287ff1fa984392a4699e0ccb549cf6f8a3f7d01bc2f`)

Source · `sec-edgar-client-0.1.3.1` profile plan SHA-256 `0a40a0e9683d47c1fc4abda3d49956db2a26514006bb41194e5cf75c88387781`. Arrows point from the consumer to a direct dependency. These are build units. They establish no runtime service boundary.

[Return to the task](../user/index.md)

---

Generated in the Git checkout from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-client-0.1.3.1`.
