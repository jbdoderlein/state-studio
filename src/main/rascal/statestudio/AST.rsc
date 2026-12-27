module statestudio::AST

import statestudio::Syntax;
import ParseTree;
import String;

data Machine = machine(str name, list[VarDecl] vars, list[EventDecl] events, list[StateDecl] states, list[Invariant] invariants);

data VarDecl = varDecl(str name, E init, loc at);
data EventDecl = eventDecl(str name, loc at);
data StateDecl = stateDecl(str name, StateKind kind, list[Trans] transitions, loc at);
data StateKind = initial() | normal() | final();
data Trans = trans(str event, E guard, str target, list[Update] updates, str label, loc at);
data Update = assign(str name, E val, loc at);
data Invariant = invariant(E condition, str label, loc at);

data E(loc at = |unknown:///|)
  = ref(str name)
  | number(int n)
  | boolean(bool b)
  | inState(str name)
  | unary(str op, E arg)
  | binary(str op, E lhs, E rhs)
  ;

@synopsis{Parse the text of a machine. This function throws ParseError when the text is not correct.}
Machine parseMachine(str text) = toMachine(parse(#start[Program], text, |machine:///source|).top);

Machine toMachine(Program p) {
  Machine m = machine("<p.name>", [], [], [], []);
  for (Decl d <- p.decls) {
    switch (d) {
      case (Decl)`var <Id x> = <Expr e>`:
        m.vars += [varDecl("<x>", toE(e), d.src)];
      case (Decl)`event <{Id ","}+ names>`:
        m.events += [eventDecl("<x>", x.src) | Id x <- names];
      case (Decl)`<Kind k> state <Id x> { <Transition* ts> }`:
        m.states += [stateDecl("<x>", toKind("<k>"), [toTrans(t) | Transition t <- ts], x.src)];
      case (Decl)`always <Expr e>`:
        m.invariants += [invariant(toE(e), "<e>", d.src)];
    }
  }
  return m;
}

StateKind toKind("initial") = initial();
StateKind toKind("final") = final();
default StateKind toKind(str _) = normal();

Trans toTrans(Transition t) {
  E guard = boolean(true);
  list[Update] updates = [];
  str label = "<t.event>";
  for (/Guard g := t.guard) {
    guard = toE(g.condition);
    label += " [<g.condition>]";
  }
  for (/Assign a := t.effect) {
    updates += [assign("<a.name>", toE(a.val), a.src)];
  }
  return trans("<t.event>", guard, "<t.target>", updates, label, t.src);
}

E toE(Expr e) = toPlainE(e)[at = e.src];

E toPlainE((Expr)`<Id x>`) = ref("<x>");
E toPlainE((Expr)`<Int n>`) = number(toInt("<n>"));
E toPlainE((Expr)`true`) = boolean(true);
E toPlainE((Expr)`false`) = boolean(false);
E toPlainE((Expr)`in <Id x>`) = inState("<x>");
E toPlainE((Expr)`(<Expr a>)`) = toPlainE(a);
E toPlainE((Expr)`!<Expr a>`) = unary("!", toE(a));
E toPlainE((Expr)`-<Expr a>`) = unary("-", toE(a));
E toPlainE((Expr)`<Expr a> * <Expr b>`) = binary("*", toE(a), toE(b));
E toPlainE((Expr)`<Expr a> / <Expr b>`) = binary("/", toE(a), toE(b));
E toPlainE((Expr)`<Expr a> % <Expr b>`) = binary("%", toE(a), toE(b));
E toPlainE((Expr)`<Expr a> + <Expr b>`) = binary("+", toE(a), toE(b));
E toPlainE((Expr)`<Expr a> - <Expr b>`) = binary("-", toE(a), toE(b));
E toPlainE((Expr)`<Expr a> \< <Expr b>`) = binary("\<", toE(a), toE(b));
E toPlainE((Expr)`<Expr a> \<= <Expr b>`) = binary("\<=", toE(a), toE(b));
E toPlainE((Expr)`<Expr a> \> <Expr b>`) = binary("\>", toE(a), toE(b));
E toPlainE((Expr)`<Expr a> \>= <Expr b>`) = binary("\>=", toE(a), toE(b));
E toPlainE((Expr)`<Expr a> == <Expr b>`) = binary("==", toE(a), toE(b));
E toPlainE((Expr)`<Expr a> != <Expr b>`) = binary("!=", toE(a), toE(b));
E toPlainE((Expr)`<Expr a> && <Expr b>`) = binary("&&", toE(a), toE(b));
E toPlainE((Expr)`<Expr a> || <Expr b>`) = binary("||", toE(a), toE(b));
E toPlainE((Expr)`<Expr a> ==\> <Expr b>`) = binary("==\>", toE(a), toE(b));
