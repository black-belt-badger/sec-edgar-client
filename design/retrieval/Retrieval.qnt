module Retrieval {
  // Inputs are API results and transport outcomes at the Client boundary.
  // Route labels stand for prepared URLs; row and byte labels stand for exact values.
  type Input = { operation: str, files: str, descriptors: List[str], recentRows: List[str],
    filing: str, primary: str, advertised: str, bytes: str,
    failAt: str, cause: str }
  pure val base: Input = { operation: "history", files: "present", descriptors: [], recentRows: ["r1"],
    filing: "", primary: "", advertised: "", bytes: "", failAt: "", cause: "" }
  pure val ordered = base.with("descriptors", ["017", "001", "017"])
  pure val twoFiles = base.with("descriptors", ["001", "002"])
  pure val missingFiles = base.with("files", "missing")
    .with("recentRows", ["r1", "r2", "r3", "r4", "r5"])
  pure val primary = base.with("operation", "primary").with("primary", "primaryUrl")
  pure val complete = base.with("operation", "complete").with("filing", "blankName")
    .with("advertised", "nestedText").with("bytes", "wholeSubmission")
  pure def failing(input: Input, route: str, cause: str): Input =
    input.with("failAt", route).with("cause", cause)

  pure val cases = [
    missingFiles.with("operation", "recent"),                               // R00
    twoFiles.with("operation", "recent").with("recentRows", ["r1", "r2"]),  // R01
    base,                                                                   // R02
    ordered,                                                                // R03
    missingFiles,                                                           // R04
    failing(base, "root", "HTTP503"),                                       // R05
    failing(twoFiles, "001", "ConnectionTimeout"),                          // R06
    failing(ordered, "001", "HTTP404"),                                     // R07
    failing(twoFiles, "002", "InvalidColumns"),                             // R08
    failing(twoFiles, "001", "AsyncCancelled"),                             // R09
    primary.with("primary", ""),                                            // R10
    primary.with("bytes", "emptyBytes"),                                    // R11
    primary.with("bytes", "documentBytes"),                                 // R12
    failing(primary.with("primary", "legacyUrl"), "legacyUrl", "HTTP404"),  // R13
    failing(primary, "primaryUrl", "ConnectionTimeout"),                    // R14
    complete,                                                               // R15
    complete.with("filing", "namedPrimary").with("advertised", "flatText"), // R16
    failing(complete, "index", "InvalidIndex"),                             // R17
    failing(complete, "index", "ThreadKilled"),                             // R18
    failing(complete, "nestedText", "HTTP403"),                             // R19
    failing(complete, "nestedText", "InvalidText"),                         // R20
    failing(complete, "nestedText", "ConnectionTimeout"),                   // R21
    failing(complete, "nestedText", "ThreadKilled"),                        // R22
  ]

  type Observation = { gets: List[str], result: List[str] }
  type State = { id: int, phase: str, route: str, remaining: List[str],
    rows: List[str], obs: Observation }
  var s: State

  pure def start(id: int): State = {
    val input = cases[id]
    { id: id, phase: "ready", remaining: [], rows: [], obs: { gets: [], result: [] },
      route: if (input.operation == "primary") input.primary
        else if (input.operation == "complete") "index" else "root" }
  }
  pure def finish(st: State, result: List[str]): State =
    st.with("phase", "done").with("obs", st.obs.with("result", result))
  pure def ready(st: State, route: str): State =
    st.with("phase", "ready").with("route", route)

  pure def fileRows(route: str): List[str] =
    if (route == "017") ["a1", "a2"] else if (route == "001") ["b1"] else ["c1"]
  // The root and historical rows can share an accession while differing in form.
  pure def accession(row: str): str =
    if (Set("r1", "a1", "b1").contains(row)) "shared" else row
  pure def gather(st: State, batch: List[str], fault: str): State = {
    val rows = st.rows.concat(batch)
    val kept = if (fault == "collapseRows")
      rows.foldl([], (acc, row) =>
        if (acc.foldl(false, (found, previous) => found or accession(previous) == accession(row)))
          acc else acc.append(row))
      else rows
    val gathered = st.with("rows", kept)
    if (st.remaining == []) finish(gathered, ["rows"].concat(kept))
    else ready(gathered.with("remaining", st.remaining.tail()), st.remaining.head())
  }

  pure def failed(st: State, input: Input, fault: str): State = {
    val cause = input.cause
    if (Set("AsyncCancelled", "ThreadKilled").contains(cause))
      finish(st, if (fault == "swallowCancel") ["clientError", "ConnectionTimeout"]
        else ["cancelled", cause])
    else if (input.operation == "history") {
      if (st.route == "root") finish(st, ["rootError", cause])
      else if (fault == "continueHistory" and st.obs.gets.length() > 2 and st.remaining != [])
        gather(st, [], fault)
      else finish(st, ["fileError", st.route, cause])
    } else if (input.operation == "primary" and cause == "HTTP404" and fault == "fallback")
      ready(st, "fallbackUrl")
    else finish(st, ["clientError", cause])
  }

  pure def receive(st: State, input: Input, fault: str): State =
    if (st.route == input.failAt) failed(st, input, fault)
    else if (input.operation == "recent") finish(st, ["rows"].concat(input.recentRows))
    else if (input.operation == "history") {
      if (st.route != "root") gather(st, fileRows(st.route), fault)
      else if (input.files == "missing" and fault != "hideMissing")
        finish(st, ["rootError", "MissingFiles"])
      else {
        val descriptors = if (fault == "dropRepeats")
          input.descriptors.foldl([], (acc, name) =>
            if (acc.foldl(false, (found, previous) => found or previous == name))
              acc else acc.append(name))
          else input.descriptors
        gather(st.with("remaining", descriptors), input.recentRows, fault)
      }
    } else if (input.operation == "primary") {
      if (fault == "conflateEmpty" and input.bytes == "emptyBytes") finish(st, ["none"])
      else finish(st, ["some", if (st.route == "fallbackUrl") "fallbackBytes" else input.bytes])
    } else if (st.route == "index")
      ready(st, if (fault == "synthesizeUrl") "nestedText" else input.advertised)
    else
      finish(st, ["complete", input.filing, st.route,
        if (fault == "extractDocument") "selectedDocument" else input.bytes])

  pure def advance(st: State, fault: str): State =
    if (st.phase == "awaiting") receive(st, cases[st.id], fault)
    else if (st.route == "") finish(st, ["none"])
    else st.with("phase", "awaiting").with("obs", st.obs.with("gets", st.obs.gets.append(st.route)))

  action init = s' = start(0)
  action move(fault: str): bool = any {
    all { s.phase != "done", s' = advance(s, fault) },
    all { s.phase == "done", s.id + 1 < cases.length(), s' = start(s.id + 1) },
  }
  action step = move("none")
  action dropRepeatsStep = move("dropRepeats")
  action collapseRowsStep = move("collapseRows")
  action hideMissingStep = move("hideMissing")
  action continueHistoryStep = move("continueHistory")
  action swallowCancelStep = move("swallowCancel")
  action fallbackStep = move("fallback")
  action conflateEmptyStep = move("conflateEmpty")
  action synthesizeUrlStep = move("synthesizeUrl")
  action extractDocumentStep = move("extractDocument")

  // Observable oracle. It does not derive results from the input or use the transition helpers.
  pure def observation(gets: List[str], result: List[str]): Observation =
    { gets: gets, result: result }
  pure val expected = [
    observation(["root"], ["rows", "r1", "r2", "r3", "r4", "r5"]),
    observation(["root"], ["rows", "r1", "r2"]),
    observation(["root"], ["rows", "r1"]),
    observation(["root", "017", "001", "017"], ["rows", "r1", "a1", "a2", "b1", "a1", "a2"]),
    observation(["root"], ["rootError", "MissingFiles"]),
    observation(["root"], ["rootError", "HTTP503"]),
    observation(["root", "001"], ["fileError", "001", "ConnectionTimeout"]),
    observation(["root", "017", "001"], ["fileError", "001", "HTTP404"]),
    observation(["root", "001", "002"], ["fileError", "002", "InvalidColumns"]),
    observation(["root", "001"], ["cancelled", "AsyncCancelled"]),
    observation([], ["none"]),
    observation(["primaryUrl"], ["some", "emptyBytes"]),
    observation(["primaryUrl"], ["some", "documentBytes"]),
    observation(["legacyUrl"], ["clientError", "HTTP404"]),
    observation(["primaryUrl"], ["clientError", "ConnectionTimeout"]),
    observation(["index", "nestedText"], ["complete", "blankName", "nestedText", "wholeSubmission"]),
    observation(["index", "flatText"], ["complete", "namedPrimary", "flatText", "wholeSubmission"]),
    observation(["index"], ["clientError", "InvalidIndex"]),
    observation(["index"], ["cancelled", "ThreadKilled"]),
    observation(["index", "nestedText"], ["clientError", "HTTP403"]),
    observation(["index", "nestedText"], ["clientError", "InvalidText"]),
    observation(["index", "nestedText"], ["clientError", "ConnectionTimeout"]),
    observation(["index", "nestedText"], ["cancelled", "ThreadKilled"]),
  ]

  val exactObservations = s.phase != "done" or s.obs == expected[s.id]
  val requestPrefixes = s.obs.gets == expected[s.id].gets.slice(0, s.obs.gets.length())
  val noEarlyResult = s.phase == "done" or s.obs.result == []
  val noCompleteReplay = s.phase != "done" or s.id != 22
}
