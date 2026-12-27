module statestudio::Main

import statestudio::App;
import salix::App;

@synopsis{Run the application on the JVM. The result stops the server.}
void() runOnJvm(loc host = |http://localhost:7000|) {
  <serve, stop> = standalone(host, studioWebApp());
  serve();
  return stop;
}
