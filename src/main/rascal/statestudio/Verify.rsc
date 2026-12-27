module statestudio::Verify

import statestudio::AST;
import statestudio::Run;
import List;
import Map;

data Finding = finding(str message, list[str] trace);
data Report = noReport() | report(int configurations, bool complete, list[Finding] findings);

@synopsis{Visit all configurations, nearest first. Thus, each trace is a shortest trace.}
Report verify(Machine m, int limit = 300) {
  Config first = startOf(m);
  map[Config, list[str]] traces = (first: []);
  list[Config] todo = [first];
  list[Finding] findings = [];
  set[str] found = {};
  bool complete = true;

  void add(str message, list[str] trace) {
    if (message notin found) {
      found += {message};
      findings += [finding(message, trace)];
    }
  }

  while (todo != []) {
    Config c = todo[0];
    todo = todo[1..];
    list[str] trace = traces[c];

    for (i <- m.invariants) {
      try {
        if (!holds(i.condition, c)) {
          add("This condition is false: <i.label>", trace);
        }
      }
      catch runError(str message): {
        add("<message> Condition: <i.label>", trace);
      }
    }

    bool stuck = true;
    for (e <- m.events) {
      switch (step(m, c, e.name)) {
        case moved(Config next, _): {
          stuck = false;
          if (next notin traces) {
            if (size(traces) < limit) {
              traces[next] = trace + [e.name];
              todo += [next];
            }
            else {
              complete = false;
            }
          }
        }
        case failed(str message): {
          stuck = false;
          add("<message> State: <c.state>, event: <e.name>", trace);
        }
      }
    }
    if (stuck, !any(s <- m.states, s.name == c.state, s.kind == final())) {
      add("No event is possible in the state <c.state>.", trace);
    }
  }
  return report(size(traces), complete, findings);
}
