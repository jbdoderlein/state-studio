module statestudio::Tests

import statestudio::App;
import statestudio::AST;
import statestudio::Check;
import statestudio::Run;
import statestudio::Verify;

private loc start1 = |machine:///source|(0, 1, <1, 0>, <1, 1>);

private list[str] messages(str text) = [p.message | p <- checkMachine(parseMachine(text), start1)];

test bool examplesHaveNoProblems() = all(e <- examples, messages(readExample(e)) == []);

test bool turnstileIsCorrect() = report(_, true, []) := verify(parseMachine(readExample("turnstile")));

test bool elevatorIsCorrect() = report(_, true, []) := verify(parseMachine(readExample("elevator")));

test bool microwaveHasShortestTrace()
  = report(_, true, [finding(_, ["more", "start", "open"])]) := verify(parseMachine(readExample("microwave")));

test bool priorities()
  = moved(Config c, _) := step(m, startOf(m), "e") && c == config("A", ("x": 7))
  when Machine m := parseMachine("machine M var x = 1 event e initial state A { on e -\> A do x := x + 2 * 3 }");

test bool typeError()
  = messages("machine M var x = 1 event e initial state A { on e when x -\> A }") == ["A condition must have type bool."];

test bool unknownState()
  = "The state B does not exist." in messages("machine M event e initial state A { on e -\> B }");

test bool divisionByZero()
  = failed("Division by zero.") := step(m, startOf(m), "e")
  when Machine m := parseMachine("machine M var x = 0 event e initial state A { on e -\> A do x := 1 / x }");
