module statestudio::Diagram

import statestudio::AST;
import salix::Core;
import salix::HTML;
import salix::Node;
import salix::SVG;
import List;
import Set;
import String;
import util::Math;

alias Point = tuple[real x, real y];
data Edge = edge(str from, str to, list[Trans] transitions);

private real halfWidth = 58.0;
private real halfHeight = 22.0;

@synopsis{Put the states in columns. The column is the distance from the initial state.}
map[str, int] columns(Machine m) {
  map[str, int] result = ();
  set[str] current = {s.name | s <- m.states, s.kind == initial()};
  int column = 0;
  while (current != {}) {
    result += (s: column | s <- current);
    current = {t.target | s <- m.states, s.name in current, t <- s.transitions, t.target notin result};
    column += 1;
  }
  // The states without a path go in a last column.
  return result + (s.name: column | s <- m.states, s.name notin result);
}

map[str, Point] layoutStates(Machine m, map[str, int] column) {
  map[str, Point] result = ();
  for (int c <- toSet([column[s.name] | s <- m.states])) {
    list[str] names = [s.name | s <- m.states, column[s.name] == c];
    for (int i <- index(names)) {
      result[names[i]] = <c * 290.0, (i - (size(names) - 1) / 2.0) * 140.0>;
    }
  }
  return result;
}

private Point towards(Point from, Point to) {
  real dx = to.x - from.x;
  real dy = to.y - from.y;
  real scale = max(abs(dx) / halfWidth, abs(dy) / halfHeight);
  return scale == 0.0 ? from : <from.x + dx / scale, from.y + dy / scale>;
}

private str at(Point p) = "<round(p.x)>,<round(p.y)>";

@synopsis{Draw the machine. A click on a possible transition sends its event.}
void diagram(Machine m, str current, set[str] possible, list[Trans] last, Msg(str) fire) {
  map[str, int] column = columns(m);
  map[str, Point] pos = layoutStates(m, column);
  list[Edge] edges = [edge(s.name, target, [t | t <- s.transitions, t.target == target])
                     | s <- m.states, target <- dup([t.target | t <- s.transitions])];
  rel[str, str] links = {<e.from, e.to> | e <- edges};

  int rows = max([size([s | s <- m.states, column[s.name] == c]) | c <- [column[s.name] | s <- m.states]]);

  tuple[str path, Point label, Point mid] route(edge(str from, str to, list[Trans] ts)) {
    Point a = pos[from];
    if (from == to) {
      real top = a.y - halfHeight;
      return <"M<at(<a.x - 22, top>)> C<at(<a.x - 40, top - 48>)> <at(<a.x + 40, top - 48>)> <at(<a.x + 22, top>)>",
              <a.x, top - 44.0 - 14.0 * (size(ts) - 1)>, a>;
    }
    Point b = pos[to];
    int span = abs(column[from] - column[to]);
    real bend = 0.0;
    if (span > 1) {
      bend = 60.0 * span + 110.0 * rows; // around the states between the two columns
    }
    else if (span == 0 || from in links[to]) {
      bend = 56.0;
    }
    real dx = b.x - a.x;
    real dy = b.y - a.y;
    real length = sqrt(dx * dx + dy * dy);
    Point normal = <dy / length, -dx / length>;
    Point control = <(a.x + b.x) / 2 + normal.x * bend, (a.y + b.y) / 2 + normal.y * bend>;
    Point mid = <(a.x + b.x) / 4 + control.x / 2, (a.y + b.y) / 4 + control.y / 2>;
    // The label is nearer to the source. Thus, labels on edges that cross do not overlap.
    Point near = <0.36 * a.x + 0.48 * control.x + 0.16 * b.x, 0.36 * a.y + 0.48 * control.y + 0.16 * b.y>;
    real above = normal.y <= 0.0 ? -8.0 - 14.0 * (size(ts) - 1) : 18.0;
    return <"M<at(towards(a, control))> Q<at(control)> <at(towards(b, control))>", <near.x + normal.x * 10, near.y + above>, mid>;
  }

  map[Edge, tuple[str path, Point label, Point mid]] routes = (e: route(e) | e <- edges);
  list[Point] points = [pos[s.name] | s <- m.states] + [*[routes[e].label, routes[e].mid] | e <- edges];
  real left = min([p.x | p <- points]) - 90;
  real top = min([p.y | p <- points]) - 40;
  real right = max([p.x | p <- points]) + 90;
  real bottom = max([p.y | p <- points]) + 50;

  svg(class("diagram"), viewBox("<round(left)> <round(top)> <round(right - left)> <round(bottom - top)>"), () {
    defs(() {
      marker(id("arrow"), viewBox("0 0 10 10"), refX("9"), refY("5"), markerWidth("7"), markerHeight("7"), orient("auto"), () {
        pathEl(d("M0,0 L10,5 L0,10 z"));
      });
    });
    for (e <- edges) {
      bool fired = any(t <- last, t in e.transitions, last != []);
      g(class(fired ? "edge fired" : "edge"), () {
        pathEl(d(routes[e].path), markerEnd("url(#arrow)"));
      });
    }
    for (s <- m.states) {
      Point p = pos[s.name];
      g(class("state <s.name == current ? "current" : ""> <s.kind == final() ? "final" : "">"), () {
        rect(x("<round(p.x - halfWidth)>"), attr("y", "<round(p.y - halfHeight)>"), width("<round(2 * halfWidth)>"), height("<round(2 * halfHeight)>"), rx("12"));
        text_(x("<round(p.x)>"), attr("y", "<round(p.y + 5)>"), s.name);
        if (s.kind == initial()) {
          circle(cx("<round(p.x - halfWidth)>"), cy("<round(p.y)>"), r("6"));
        }
      });
    }
    // The labels come last. Thus, no line or state hides them.
    for (e <- edges, int i <- index(e.transitions)) {
      Trans t = e.transitions[i];
      bool ready = e.from == current && t.event in possible;
      list[value] attrs = [x("<round(routes[e].label.x)>"), attr("y", "<round(routes[e].label.y + 14 * i)>"), class(ready ? "ready" : "label")];
      if (ready) {
        attrs += [onClick(fire(t.event))];
      }
      svgBuild(attrs + [t.label], "text");
    }
  });
}
