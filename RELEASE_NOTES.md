# Pacman Updates 1.2.2

- Newly published updates stay visible in the open window.
- Translations are validated before installing or bundling.
- Relative `./install.sh --bundle` paths are resolved, and the translation guard
  has a regression test.

```sh
kpackagetool6 -t Plasma/Applet -i io.github.pacman.updates-1.2.2.plasmoid
```
