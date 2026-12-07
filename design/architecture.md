# Package boundaries

`sec-edgar-api` prepares the data requests, decodes their replies and
builds validated filing URLs. The public `SEC.Edgar.Client` façade
executes the prepared operations and retrieves primary documents over
HTTPS. One client shares its manager, User-Agent and start-time scheduler
across data and archive requests.

The private `client-internal` Cabal sublibrary holds that implementation
and the injected transport and clock. The façade, test suite and
[tutorial executable](../app/edgar-tutorials/Main.hs) share this
sublibrary. The [filing example](../examples/ReadFiling.hs) and the other
reusable examples call public operations. Hspec runs them against
recorded or synthetic responses.

The [verification workflow](../CONTRIBUTING.md#verify-and-reproduce-ci)
checks the public package boundary again using an installed consumer of
each source archive.
