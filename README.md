# State Studio

A small language workbench for state machines, written in Rascal and Salix.
It runs on the JVM, and `rascal-wasm-maven-plugin` packages it as a static web application.

- The editor parses and checks the text after each change.
- The diagram shows the current state. Click a blue label to send its event.
- **Simulate** runs the machine. Click a moment in the history to go back.
- **Verify** visits all configurations and finds a shortest path to each problem. The microwave example has a bug.
- **Code** generates a JavaScript class.

## Build the web application

The plugin must be in the local Maven repository.

```sh
mvn package              # writes target/rascal-wasm/
mvn rascal-wasm:serve    # http://localhost:8080
```

This site contains the Rascal interpreter. To compile the application to one Wasm file, give a checkout of
[rascal-wasm-interpreter](https://github.com/jbdoderlein/rascal-wasm-interpreter) at the version of the plugin.
This needs Rust with the target `wasm32-unknown-unknown`.

```sh
mvn package -Drascal-wasm.compiled=true -Drascal-wasm.runtimeCheckout=/path/to/rascal-wasm-interpreter
```

After each push to `main`, `.github/workflows/pages.yml` publishes the compiled application on
<https://jbdoderlein.github.io/state-studio/>.

If the Rascal compiler reports `MultipleKey` after you rename a declaration, run `mvn clean package`.

## Run on the JVM

Start a Rascal terminal in this directory:

```text
import statestudio::Main;
stop = runOnJvm();       // http://localhost:7000
stop();
```

Run the tests with `import statestudio::Tests;` and `:test`.

## Modules

| Module | Contents |
| --- | --- |
| `Syntax`, `AST` | Grammar, and conversion with concrete patterns |
| `Check` | Names, types, unreachable states, unused events |
| `Run`, `Verify` | One step, and all configurations (maximum 300) |
| `Generate` | JavaScript |
| `Diagram`, `App` | SVG diagram, and the Salix application |
| `Main`, `Tests` | JVM server, and tests |

## Example

```text
machine Turnstile
var visitors = 0
event coin, push

initial state Locked {
  on coin when visitors < 3 -> Unlocked
}
state Unlocked {
  on push -> Locked do visitors := visitors + 1
}
always in Unlocked ==> visitors < 3
```
