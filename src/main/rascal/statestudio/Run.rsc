module statestudio::Run

import statestudio::AST;
import List;

alias Env = map[str, value];
data Config = config(str state, Env env);

data Outcome
  = moved(Config next, Trans by)
  | ignored()
  | failed(str message)
  ;

data RunError = runError(str message);

Config startOf(Machine m) {
  Env env = ();
  for (v <- m.vars) {
    env[v.name] = eval(v.init, config("", env));
  }
  return config([s.name | s <- m.states, s.kind == initial()][0], env);
}

@synopsis{Handle one event. The first transition with a true guard occurs.}
Outcome step(Machine m, Config c, str event) {
  try {
    for (s <- m.states, s.name == c.state, t <- s.transitions, t.event == event, holds(t.guard, c)) {
      Config next = c;
      for (u <- t.updates) {
        next.env[u.name] = eval(u.val, next);
      }
      next.state = t.target;
      return moved(next, t);
    }
    return ignored();
  }
  catch runError(str message): {
    return failed(message);
  }
}

list[str] enabled(Machine m, Config c) = [e.name | e <- m.events, ignored() !:= step(m, c, e.name)];

bool holds(E e, Config c) {
  if (bool b := eval(e, c)) {
    return b;
  }
  throw runError("The condition is not a bool.");
}

int intOf(E e, Config c) {
  if (int i := eval(e, c)) {
    return i;
  }
  throw runError("The operand is not an int.");
}

int divisor(E e, Config c) {
  int i = intOf(e, c);
  if (i == 0) {
    throw runError("Division by zero.");
  }
  return i;
}

value eval(ref(str x), Config c) = c.env[x];
value eval(number(int n), Config _) = n;
value eval(boolean(bool b), Config _) = b;
value eval(inState(str x), Config c) = c.state == x;
value eval(unary("!", E a), Config c) = !holds(a, c);
value eval(unary("-", E a), Config c) = -intOf(a, c);
value eval(binary("*", E a, E b), Config c) = intOf(a, c) * intOf(b, c);
value eval(binary("/", E a, E b), Config c) = intOf(a, c) / divisor(b, c);
value eval(binary("%", E a, E b), Config c) = intOf(a, c) % divisor(b, c);
value eval(binary("+", E a, E b), Config c) = intOf(a, c) + intOf(b, c);
value eval(binary("-", E a, E b), Config c) = intOf(a, c) - intOf(b, c);
value eval(binary("\<", E a, E b), Config c) = intOf(a, c) < intOf(b, c);
value eval(binary("\<=", E a, E b), Config c) = intOf(a, c) <= intOf(b, c);
value eval(binary("\>", E a, E b), Config c) = intOf(a, c) > intOf(b, c);
value eval(binary("\>=", E a, E b), Config c) = intOf(a, c) >= intOf(b, c);
value eval(binary("==", E a, E b), Config c) = eval(a, c) == eval(b, c);
value eval(binary("!=", E a, E b), Config c) = eval(a, c) != eval(b, c);
value eval(binary("&&", E a, E b), Config c) = holds(a, c) && holds(b, c);
value eval(binary("||", E a, E b), Config c) = holds(a, c) || holds(b, c);
value eval(binary("==\>", E a, E b), Config c) = !holds(a, c) || holds(b, c);
