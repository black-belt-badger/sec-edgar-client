module Pacing {
  // One invocation per caller. Time advances in 62.5 ms ticks.
  pure val callers = Set(1, 2, 3, 4)
  pure val hosts = Set("www.sec.gov", "data.sec.gov")
  pure val interval = 2
  pure val absent = -1

  type Call = { phase: str, previous: int, puts: int }
  type Start = { caller: int, host: str, at: int }
  type State = { now: int, owner: int, stamp: int, calls: int -> Call, starts: List[Start] }
  var s: State

  action init = s' = {
    now: 0, owner: 0, stamp: absent, starts: [],
    calls: callers.mapBy(_ => { phase: "ready", previous: absent, puts: 0 }),
  }

  action tick = all { s.now < 4, s' = s.with("now", s.now + 1) }

  // takeMVar. Keep a copy of the value even while the slot is held.
  action admit(c: int): bool = all {
    s.owner == 0, s.calls.get(c).phase == "ready",
    s' = s.with("owner", c).with("calls",
      s.calls.set(c, { phase: "waiting", previous: s.stamp, puts: 0 })),
  }

  // The callback and finally both try to release. Only the first puts the MVar.
  pure def release(state: State, c: int, time: int): State = {
    val call = state.calls.get(c)
    if (call.puts > 0) state
    else state.with("owner", 0).with("stamp", time)
      .with("calls", state.calls.set(c, call.with("puts", call.puts + 1)))
  }

  action notifyStart(c: int): bool = {
    nondet h = hosts.oneOf()
    val call = s.calls.get(c)
    val entered = s.with("calls", s.calls.set(c, call.with("phase", "responding")))
      .with("starts", s.starts.append({ caller: c, host: h, at: s.now }))
    all {
      s.owner == c,
      call.previous == absent or s.now - call.previous >= interval,
      s' = release(entered, c, s.now),
    }
  }

  action finish(c: int, cancel: bool, faulty: bool): bool = {
    val call = s.calls.get(c)
    val waiting = call.phase == "waiting"
    val outcome = if (not(cancel)) "completed" else if (waiting) "cancelledWait" else "cancelledFlight"
    val ended = s.with("calls", s.calls.set(c, call.with("phase", outcome)))
    val result = release(ended, c, call.previous)
    all {
      (cancel and waiting) or call.phase == "responding",
      // Fault control: overwrite a reported start with a real older timestamp.
      s' = if (faulty and cancel and not(waiting) and call.previous != absent)
        result.with("stamp", call.previous) else result,
    }
  }

  action move(faulty: bool): bool = {
    nondet c = callers.oneOf()
    any { admit(c), notifyStart(c), finish(c, true, faulty), finish(c, false, faulty) }
  }
  action step = any { tick, move(false) }
  action faultyStep = any { tick, move(true) }

  // History is independent of the mutable slot and includes both hosts.
  val spaced = s.starts.indices().forall(i =>
    i == 0 or s.starts[i].at - s.starts[i - 1].at >= interval)
  val latestStart = s.stamp == (if (s.starts.length() == 0) absent
    else s.starts[s.starts.length() - 1].at)
  val startsAgree = callers.forall(c => {
    val sent = Set("responding", "completed", "cancelledFlight").contains(s.calls.get(c).phase)
    s.starts.indices().filter(i => s.starts[i].caller == c).size() == (if (sent) 1 else 0)
  })
  val oneRelease = callers.forall(c => {
    val call = s.calls.get(c)
    val waiting = call.phase == "waiting"
    (waiting == (s.owner == c)) and
      call.puts == (if (call.phase == "ready" or waiting) 0 else 1)
  })

  // Deliberately false. A counterexample must exercise overlapping hosts.
  val noOverlap = not(and {
    s.starts == [
      { caller: 1, host: "www.sec.gov", at: 0 },
      { caller: 2, host: "data.sec.gov", at: 2 },
    ],
    s.calls.get(1).phase == "responding",
  })

  // Restrict only this witness to the cut points of the Hspec example.
  // Every transition still has to be a step of the checked scheduler.
  action recoveryStep = all {
    s.now == 0 or s.calls.get(1).phase == "completed",
    s.now != 0 or s.calls.get(2).phase != "cancelledWait",
    s.now < 2 or s.calls.get(2).phase == "cancelledWait",
    s.now < 3 or s.calls.get(3).phase == "cancelledFlight",
    step,
  }

  // The cancelled waiter held the slot after start 1 and before start 3.
  val noRecovery = not(and {
    s.starts == [
      { caller: 1, host: "www.sec.gov", at: 0 },
      { caller: 3, host: "www.sec.gov", at: 2 },
      { caller: 4, host: "www.sec.gov", at: 4 },
    ],
    s.calls.get(1).phase == "completed",
    s.calls.get(2).phase == "cancelledWait", s.calls.get(2).previous == 0,
    s.calls.get(3).phase == "cancelledFlight",
  })
}
