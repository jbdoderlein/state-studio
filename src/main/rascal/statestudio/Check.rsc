module statestudio::Check

import statestudio::AST;
import List;
import Relation;
import Set;

data Problem = problem(bool fatal, str message, loc at);
data Type = intType() | boolType() | unknownType();

str show(intType()) = "int";
str show(boolType()) = "bool";
str show(unknownType()) = "unknown";

@synopsis{Find errors (fatal) and warnings in a machine.}
list[Problem] checkMachine(Machine m, loc whole) {
  list[Problem] problems = [];
  void error(str message, loc at) { problems += [problem(true, message, at)]; }
  void warning(str message, loc at) { problems += [problem(false, message, at)]; }

  void duplicates(str kind, lrel[str, loc] names) {
    set[str] seen = {};
    for (<str x, loc at> <- names) {
      if (x in seen) {
        error("The <kind> <x> has two declarations.", at);
      }
      seen += {x};
    }
  }
  duplicates("variable", [<v.name, v.at> | v <- m.vars]);
  duplicates("event", [<e.name, e.at> | e <- m.events]);
  duplicates("state", [<s.name, s.at> | s <- m.states]);

  set[str] states = {s.name | s <- m.states};
  set[str] events = {e.name | e <- m.events};
  map[str, Type] env = ();

  Type typeOf(E e) {
    void expect(E arg, Type t) {
      Type found = typeOf(arg);
      if (found != t, found != unknownType()) {
        error("This expression has type <show(found)>, but <show(t)> is necessary.", arg.at);
      }
    }
    switch (e) {
      case number(_): return intType();
      case boolean(_): return boolType();
      case ref(str x): {
        if (x in env) {
          return env[x];
        }
        error("The variable <x> has no declaration.", e.at);
        return unknownType();
      }
      case inState(str x): {
        if (x notin states) {
          error("The state <x> does not exist.", e.at);
        }
        return boolType();
      }
      case unary(str op, E arg): {
        Type t = op == "!" ? boolType() : intType();
        expect(arg, t);
        return t;
      }
      case binary(str op, E lhs, E rhs): {
        if (op in {"==", "!="}) {
          Type t = typeOf(lhs);
          if (t == unknownType()) {
            typeOf(rhs);
          }
          else {
            expect(rhs, t);
          }
          return boolType();
        }
        Type arg = op in {"&&", "||", "==\>"} ? boolType() : intType();
        expect(lhs, arg);
        expect(rhs, arg);
        return op in {"+", "-", "*", "/", "%"} ? intType() : boolType();
      }
    }
    return unknownType();
  }

  void condition(E e) {
    Type t = typeOf(e);
    if (t == intType()) {
      error("A condition must have type bool.", e.at);
    }
  }

  for (v <- m.vars) {
    env[v.name] = typeOf(v.init);
  }
  for (i <- m.invariants) {
    condition(i.condition);
  }

  int starts = size([s | s <- m.states, s.kind == initial()]);
  if (starts != 1) {
    error("A machine must have one initial state. This machine has <starts>.", whole);
  }

  for (s <- m.states) {
    set[str] always = {};
    for (t <- s.transitions) {
      if (t.event notin events) {
        error("The event <t.event> has no declaration.", t.at);
      }
      if (t.target notin states) {
        error("The state <t.target> does not exist.", t.at);
      }
      condition(t.guard);
      if (t.event in always) {
        warning("This transition cannot occur. An earlier transition always handles <t.event>.", t.at);
      }
      if (boolean(true) := t.guard) {
        always += {t.event};
      }
      for (u <- t.updates) {
        Type found = typeOf(u.val);
        if (u.name notin env) {
          error("The variable <u.name> has no declaration.", u.at);
        }
        else if (found != env[u.name], found != unknownType(), env[u.name] != unknownType()) {
          error("The variable <u.name> has type <show(env[u.name])>, but the value has type <show(found)>.", u.at);
        }
      }
    }
    if (s.transitions == [], s.kind != final()) {
      warning("The state <s.name> has no transitions. Use \"final\" if this is correct.", s.at);
    }
  }

  // The graph ignores the guards. "Verify" also uses the guards.
  rel[str, str] graph = {<s.name, t.target> | s <- m.states, t <- s.transitions};
  set[str] reachable = (graph*)[{s.name | s <- m.states, s.kind == initial()}] + {s.name | s <- m.states, s.kind == initial()};
  for (starts == 1, s <- m.states, s.name notin reachable) {
    warning("No path goes to the state <s.name>.", s.at);
  }
  set[str] used = {t.event | s <- m.states, t <- s.transitions};
  for (e <- m.events, e.name notin used) {
    warning("No transition uses the event <e.name>.", e.at);
  }
  return problems;
}

bool hasErrors(list[Problem] ps) = any(p <- ps, p.fatal);
