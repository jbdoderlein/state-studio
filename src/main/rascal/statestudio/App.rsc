module statestudio::App

import statestudio::AST;
import statestudio::Check;
import statestudio::Diagram;
import statestudio::Generate;
import statestudio::Run;
import statestudio::Verify;

import salix::App;
import salix::Core;
import salix::HTML;
import salix::Index;

import IO;
import List;
import ParseTree;
import Set;
import String;
import util::Math;

data Tab = simulateTab() | verifyTab() | codeTab();

alias Moment = tuple[str event, Config config, list[Trans] by];

alias Model = tuple[
  str example,
  str text,
  list[Problem] problems,
  Machine machine,        // the last machine without errors
  list[Moment] history,
  int position,
  bool playing,
  str failure,
  Tab tab,
  Report report
];

data Msg
  = load(str example)
  | edit(str text)
  | fire(str event)
  | goTo(int position)
  | restart()
  | togglePlay()
  | tick(int time)
  | open(Tab tab)
  | runVerify()
  | replay(list[str] trace)
  | download()
  | done()
  ;

public list[str] examples = ["turnstile", "microwave", "elevator"];

str readExample(str name) = readFile(|project://state-studio/src/main/rascal/statestudio/examples| + "<name>.sm");

Model init() = loadExample("turnstile");

Model loadExample(str name)
  = compile(<name, "", [], machine("", [], [], [], []), [], 0, false, "", simulateTab(), noReport()>, readExample(name));

@synopsis{Parse and check the text. The previous machine stays when the text has errors.}
Model compile(Model m, str text) {
  m.text = text;
  try {
    Machine new = parseMachine(text);
    m.problems = checkMachine(new, |machine:///source|(0, 1, <1, 0>, <1, 1>));
    if (!hasErrors(m.problems)) {
      m.machine = new;
      m.report = noReport();
      m = rewind(m);
    }
  }
  catch ParseError(loc at): {
    m.problems = [problem(true, "The syntax is not correct here.", at)];
  }
  catch runError(str message): {
    m.problems = [problem(true, "The machine cannot start. <message>", |machine:///source|(0, 1, <1, 0>, <1, 1>))];
  }
  if (hasErrors(m.problems)) {
    m.playing = false;
  }
  return m;
}

Model rewind(Model m) {
  m.history = [<"", startOf(m.machine), []>];
  m.position = 0;
  m.failure = "";
  return m;
}

Config now(Model m) = m.history[m.position].config;

@synopsis{Send an event to the machine. A new event removes the moments after the current position.}
Model send(Model m, str event) {
  switch (step(m.machine, now(m), event)) {
    case moved(Config next, Trans by): {
      m.history = m.history[..m.position + 1] + [<event, next, [by]>];
      m.position += 1;
      m.failure = "";
    }
    case failed(str message): {
      m.failure = message;
      m.playing = false;
    }
  }
  return m;
}

Model update(Msg msg, Model m) {
  switch (msg) {
    case load(str example): m = loadExample(example);
    case edit(str text): m = compile(m, text);
    case fire(str event): m = send(m, event);
    case goTo(int position): m.position = position;
    case restart(): m = rewind(m);
    case togglePlay(): m.playing = !m.playing;
    case tick(int _): {
      list[str] events = enabled(m.machine, now(m));
      if (events == []) {
        m.playing = false;
      }
      else {
        m = send(m, events[arbInt(size(events))]);
      }
    }
    case open(Tab tab): m.tab = tab;
    case runVerify(): m.report = verify(m.machine);
    case replay(list[str] trace): {
      m = (rewind(m) | send(it, event) | event <- trace);
      m.playing = false;
      m.tab = simulateTab();
    }
    case download(): do(downloadTextFile(done(), "<m.machine.name>.js", toJavaScript(m.machine)));
  }
  return m;
}

list[Sub] subs(Model m) = [timeEvery(tick, 600) | m.playing];

void view(Model m) {
  header(() {
    h1("State Studio");
    span("Edit a state machine, run it, verify it, and generate code.");
    label(() {
      text("Example ");
      select(id("example"), onChange(load), () {
        for (str name <- examples) {
          option(\value(name), selected(name == m.example), name);
        }
      });
    });
  });
  main(() {
    section(class("source"), () {
      editor(m);
      problemList(m.problems);
    });
    section(class("machine"), () {
      div(class(hasErrors(m.problems) ? "canvas old" : "canvas"), () {
        diagram(m.machine, now(m).state, toSet(enabled(m.machine, now(m))), m.history[m.position].by, fire);
      });
      nav(() {
        for (<Tab t, str name> <- [<simulateTab(), "Simulate">, <verifyTab(), "Verify">, <codeTab(), "Code">]) {
          button(class(t == m.tab ? "tab selected" : "tab"), onClick(open(t)), name);
        }
      });
      div(class("panel"), () {
        switch (m.tab) {
          case simulateTab(): simulateView(m);
          case verifyTab(): verifyView(m);
          case codeTab(): codeView(m);
        }
      });
    });
  });
}

void editor(Model m) {
  int lines = size(split("\n", m.text)) + 1;
  // An error replaces a warning on the same line.
  map[int, bool] marks = (p.at.begin.line: false | p <- m.problems, !p.fatal) + (p.at.begin.line: true | p <- m.problems, p.fatal);
  div(class("editor"), () {
    div(class("gutter"), () {
      for (int i <- [1..lines + 1]) {
        div(class(i in marks ? (marks[i] ? "error" : "warning") : "line"), "<i>");
      }
    });
    textarea(id("text"), rows(lines), spellcheck(false), wrap("off"), \value(m.text), onInput(edit));
  });
}

void problemList(list[Problem] problems) {
  ul(class("problems"), () {
    if (problems == []) {
      li(class("good"), "No problems.");
    }
    for (p <- problems) {
      li(class(p.fatal ? "error" : "warning"), "Line <p.at.begin.line>: <p.message>");
    }
  });
}

void simulateView(Model m) {
  Config c = now(m);
  list[str] possible = enabled(m.machine, c);
  div(class("row"), () {
    for (e <- m.machine.events) {
      button(class("event"), disabled(e.name notin possible), onClick(fire(e.name)), e.name);
    }
    button(class("play"), onClick(togglePlay()), m.playing ? "Pause" : "Play");
    button(class("restart"), onClick(restart()), "Restart");
  });
  if (m.failure != "") {
    p(class("failure"), m.failure);
  }
  // The tbody is necessary. The browser adds one to the initial page, and then Salix cannot find the rows.
  table(class("vars"), () {
    tbody(() {
      tr(() { th("state"); td(c.state); });
      for (v <- m.machine.vars) {
        tr(() { th(v.name); td("<c.env[v.name]>"); });
      }
    });
  });
  h3("History");
  div(class("row history"), () {
    for (int i <- index(m.history)) {
      Moment moment = m.history[i];
      button(class(i == m.position ? "moment selected" : "moment"), onClick(goTo(i)),
             i == 0 ? moment.config.state : "<moment.event> → <moment.config.state>");
    }
  });
}

void verifyView(Model m) {
  p("Visit all configurations of <m.machine.name>. Find false conditions, dead ends, and divisions by zero.");
  button(class("verify"), onClick(runVerify()), "Verify");
  if (report(int configurations, bool complete, list[Finding] findings) := m.report) {
    p(class("summary"), "<configurations> configurations, <complete ? "complete" : "not complete (limit)">, <size(findings)> findings.");
    for (f <- findings) {
      div(class("finding"), () {
        strong(f.message);
        p("Events: <f.trace == [] ? "none" : intercalate(", ", f.trace)>");
        button(class("replay"), onClick(replay(f.trace)), "Replay");
      });
    }
  }
}

void codeView(Model m) {
  button(class("download"), onClick(download()), "Download");
  pre(class("code"), toJavaScript(m.machine));
}

SalixApp[Model] studioApp(str id = "studio")
  = makeApp(id, init, withIndex("State Studio", id, view, css = ["/statestudio/style.css"]), update, subs = subs);

App[Model] studioWebApp() = webApp(studioApp(), |project://state-studio/src/main/rascal|);
