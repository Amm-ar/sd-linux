# sd-linux plugins

Setup copies each folder here to `~/.local/share/inir/plugins` and links it into the shell. These copies are the ones to
edit: install and update put them back over what is there.

- `iris` is a modified copy of iRiS 2.33.177 from the same hub (MIT, `iris/LICENSE`), so the hub no longer updates it.
  The changes: Wi-Fi, cable, mobile data, hotspot (with its devices) and Bluetooth settings in the Control Center, a Touch page in Settings, the Dock stays in the overview and opens into a grid of every app, and holding a control opens its list.
- `removed.txt` lists the hub families setup and update leave out. `inir hub install <id>` still brings one back by hand.
