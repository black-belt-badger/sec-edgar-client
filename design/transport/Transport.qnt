module Transport {
  // A case supplies already classified wire events and an API decoder result.
  // Status 0 represents a dropped connection before response acquisition.
  type Input = { identity: bool, execute: bool, interim: List[int], finalCode: int,
    coding: str, body: str, api: str, cancel: str }
  pure def reply(coding: str, body: str, api: str): Input = {
    identity: true, execute: true, interim: [], finalCode: 200,
    coding: coding, body: body, api: api, cancel: "none",
  }
  pure val plain = reply("absent", "complete", "Success")
  pure val gzip = reply("gzip", "complete", "Success")
  pure val hints = [103, 102]
  pure val cases = [
    plain.with("identity", false).with("execute", false),                   // T00
    plain.with("execute", false),                                           // T01
    plain,                                                                 // T02
    reply("identity", "complete", "Success"),                               // T03
    gzip,                                                                  // T04
    plain.with("interim", hints),                                           // T05
    gzip.with("finalCode", 302).with("body", "lateMember"),                   // T06
    gzip.with("interim", hints).with("finalCode", 429).with("body", "junk"),   // T07
    plain.with("finalCode", 0),                                             // T08
    reply("repeated", "complete", "Success"),                               // T09
    reply("unsupported", "complete", "Success"),                            // T10
    gzip.with("body", "lateMember"),                                        // T11
    gzip.with("body", "junk"),                                              // T12
    gzip.with("api", "InvalidJson"),                                        // T13
    gzip.with("api", "InvalidPayload"),                                     // T14
    plain.with("interim", [103]).with("cancel", "headers"),                   // T15
    gzip.with("cancel", "gzipTail"),                                        // T16
    plain.with("finalCode", 299),                                            // T17
    gzip.with("finalCode", 300).with("body", "junk"),                         // T18
  ]

  pure def successful(code: int): bool = 200 <= code and code <= 299

  type Observation = { gets: int, agents: int, identifies: bool, interim: List[int],
    status: int, route: str, interpretedPayload: bool, acquired: bool, closed: bool, outcome: str }
  type State = { id: int, phase: str, wire: Observation }
  var s: State

  pure val empty: Observation = {
    gets: 0, agents: 0, identifies: false, interim: [], status: 0, route: "none",
    interpretedPayload: false, acquired: false, closed: false, outcome: "pending",
  }
  pure def start(id: int): State = { id: id, phase: "create", wire: empty }
  pure def phase(st: State, p: str): State = st.with("phase", p)
  pure def finish(st: State, outcome: str, close: bool): State =
    phase(st, "done").with("wire", st.wire.with("outcome", outcome)
      .with("closed", close and st.wire.acquired))
  pure def headers(st: State, input: Input, fault: str): State = {
    val obs = st.wire
    val index = obs.interim.length()
    if (index < input.interim.length() and fault != "interimFinal")
      st.with("wire", obs.with("interim", obs.interim.append(input.interim[index])))
    else if (input.cancel == "headers") finish(st, "Cancelled", true)
    else if (input.finalCode == 0) finish(st, "TransportError", true)
    else phase(st, "status").with("wire", obs.with("acquired", true).with("status",
      if (index < input.interim.length()) input.interim[index] else input.finalCode))
  }

  pure def classify(st: State, input: Input, fault: str): State = {
    val coding = input.coding
    if ((coding == "repeated" and fault != "acceptRepeated") or
        (coding == "unsupported" and fault != "acceptUnsupported"))
      finish(st, "TransportError", true)
    else phase(st, "body").with("wire", st.wire.with("route",
      if (coding == "gzip") "gzip" else "plain"))
  }

  // Decoded chunks may already exist here. Only a validated end permits interpretation.
  pure def finishGzip(st: State, input: Input, fault: str): State =
    if (input.cancel == "gzipTail")
      finish(st, if (fault == "swallowCancel") "TransportError" else "Cancelled",
        fault != "leakResponse")
    else if ((input.body == "lateMember" and fault != "acceptLate") or
        (input.body == "junk" and fault != "acceptJunk"))
      finish(st, "TransportError", true)
    else phase(st, "interpret")

  pure def advance(st: State, fault: str): State = {
    val input = cases[st.id]
    val obs = st.wire
    if (st.phase == "create") {
      if (not(input.identity)) finish(st, "InvalidIdentity", true)
      else if (not(input.execute)) finish(st, "Created", true)
      else phase(st, "ready")
    } else if (st.phase == "ready")
      phase(st, "headers").with("wire", obs.with("gets", 1)
        .with("agents", if (fault == "duplicateAgent") 2 else 1).with("identifies", true))
    else if (st.phase == "headers") headers(st, input, fault)
    else if (st.phase == "status") {
      if (successful(obs.status) or fault == "decodeStatus") phase(st, "coding")
      else if (obs.status == 302 and obs.gets == 1 and fault == "retryRedirect")
        phase(st, "headers").with("wire", sent.with("gets", 2))
      else finish(st, "UnsuccessfulStatus", true)
    } else if (st.phase == "coding") classify(st, input, fault)
    else if (st.phase == "body") phase(st, if (obs.route == "gzip") "gzipTail" else "interpret")
    else if (st.phase == "gzipTail") finishGzip(st, input, fault)
    else finish(st.with("wire", obs.with("interpretedPayload", true)),
      if (fault == "collapseError" and input.api != "Success") "TransportError" else input.api, true)
  }

  action init = s' = start(0)
  action move(fault: str): bool = any {
    all { s.phase != "done", s' = advance(s, fault) },
    all { s.phase == "done", s.id + 1 < cases.length(), s' = start(s.id + 1) },
  }
  action step = move("none")
  action duplicateAgentStep = move("duplicateAgent")
  action retryRedirectStep = move("retryRedirect")
  action interimFinalStep = move("interimFinal")
  action decodeStatusStep = move("decodeStatus")
  action acceptRepeatedStep = move("acceptRepeated")
  action acceptUnsupportedStep = move("acceptUnsupported")
  action acceptLateStep = move("acceptLate")
  action acceptJunkStep = move("acceptJunk")
  action collapseErrorStep = move("collapseError")
  action swallowCancelStep = move("swallowCancel")
  action leakResponseStep = move("leakResponse")

  // The expected observations are specified independently of the transition rules.
  pure val sent = empty.with("gets", 1).with("agents", 1).with("identifies", true)
  pure def response(code: int): Observation =
    sent.with("acquired", true).with("closed", true).with("status", code)
  pure val ok = response(200)
  pure val interpreted = ok.with("interpretedPayload", true)
  pure val success = interpreted.with("outcome", "Success")
  pure val transport = ok.with("outcome", "TransportError")
  pure val expected = [
    empty.with("outcome", "InvalidIdentity"),
    empty.with("outcome", "Created"),
    success.with("route", "plain"),
    success.with("route", "plain"),
    success.with("route", "gzip"),
    success.with("route", "plain").with("interim", [103, 102]),
    response(302).with("outcome", "UnsuccessfulStatus"),
    response(429).with("outcome", "UnsuccessfulStatus").with("interim", [103, 102]),
    sent.with("outcome", "TransportError"),
    transport,
    transport,
    transport.with("route", "gzip"),
    transport.with("route", "gzip"),
    interpreted.with("route", "gzip").with("outcome", "InvalidJson"),
    interpreted.with("route", "gzip").with("outcome", "InvalidPayload"),
    sent.with("outcome", "Cancelled").with("interim", [103]),
    ok.with("route", "gzip").with("outcome", "Cancelled"),
    success.with("status", 299).with("route", "plain"),
    response(300).with("outcome", "UnsuccessfulStatus"),
  ]

  val exactObservations = s.phase != "done" or s.wire == expected[s.id]
  val noWireDuringCreation = not(Set("create", "ready").contains(s.phase)) or s.wire == empty
  val statusBeforeBody =
    (s.wire.route == "none" and not(s.wire.interpretedPayload)) or successful(s.wire.status)
  val noCompleteReplay = s.phase != "done" or s.id != 18
}
