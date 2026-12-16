# AeroCore Browser

AeroCore Browser is a controller-first browser for the Gaming Mode of SteamOS-like systems. It uses Qt 6 for the interface, CEF for web pages, and SDL2 for gamepad input. Manage websites as named entries, with related tabs grouped into website sessions. It also supports browsing history and per-site zoom, with a full-screen interface designed for TV and handheld displays.

## Screenshots

### Home and bookmarks

![AeroCore Browser home and bookmarks](docs/images/home-bookmarks.jpg)

### Controller guide

![AeroCore Browser controller guide](docs/images/controller-guide.jpg)

## Build and run

The target platform is Linux x86_64. Build in Desktop Mode and check focus, cursor, controller, and media behavior in Gaming Mode under gamescope.

If you are building on an immutable system, use the included `distrobox.ini` with [Distrobox](https://distrobox.it/) and Podman or Docker. It provides a Debian 13 environment with Qt 6, SDL2, and the other build dependencies. For other environments, refer to `distrobox.ini` when installing the build dependencies.

Create and enter the container from the project directory. Distrobox obtains the image when it is not already available locally:

```bash
distrobox assemble create
distrobox enter aerocore-browser-dev
```

From the project directory inside Distrobox:

```bash
make
./run.sh --windowed
```

`make` downloads the pinned CEF SDK on the first build. To use an already extracted CEF SDK, set `CEF_ROOT=/absolute/path/to/cef_binary_<version>_linux64` when running `make`.

To test a development build in Gaming Mode, add `run.sh` to Steam as a non-Steam game. For platform-specific build details, see [the build guide](docs/how_to_build.md).

## Makefile targets

Run `make <target>` from the project root. The paths below use the [Makefile](Makefile) defaults.

| Development target | What it does |
| --- | --- |
| `all` (default), `build` | Configure and compile a Debug build in `build/`. |
| `configure` | Generate the CMake build files without compiling. |
| `run` | Build and launch the browser through `run.sh`. |
| `configure-asan`, `build-asan`, `run-asan` | Configure, build, or run with AddressSanitizer and UndefinedBehaviorSanitizer in `build-asan/`. |
| `info` | Print the CEF, compiler, build, and packaging settings. |
| `clean` | Run CMake's clean target in `BUILD_DIR`, keeping its configuration. |
| `distclean` | Remove `BUILD_DIR` and any top-level `CMakeCache.txt` and `CMakeFiles/`. This leaves `dist/` intact. |

| CEF target | What it does |
| --- | --- |
| `cef-bootstrap` | Download and extract the pinned CEF SDK if missing. Normal builds run this step automatically. |
| `cef-build-check` | Check prerequisites and free space for building CEF from source. |
| `cef-build-proprietary` | Build CEF from source with proprietary codec support. |
| `cef-install-proprietary` | Install the locally built CEF distribution into `CEF_ROOT`. |

| Packaging target | What it does |
| --- | --- |
| `check-appimage-host` | Verify that the build host runs Linux x86_64. Both `install` and `package-appimage` run this check. |
| `install` | Build a Release bundle, install it for the current user, and register a Steam shortcut on first install. The default location is `$XDG_DATA_HOME/aerocore-browser` or `~/.local/share/aerocore-browser`. |
| `package-portable` | Build the browser and updater in the selected `BUILD_TYPE` (default `Debug`). Write `dist/aerocore-browser-portable/` and a matching `.tar.gz` archive. Set `PACKAGE_ARCHIVE=0` to skip the archive. |
| `package-appimage` | Build a Release installer, runtime update archive, and archive checksum in `dist/` for one distribution variant. |

## AppImage contents

Running the AppImage without arguments opens the graphical installer. After installation, launch the browser from the application menu or Steam.

| Component | Included files and resources |
| --- | --- |
| Installer | The AppImage entry point (`AppRun`), graphical installer, Chinese translation, and install and uninstall script. |
| Browser | `aerocore-browser`, `run.sh`, the installed application's `InstalledAppRun` launcher, CEF libraries and resources, Qt plugins, QML modules, and runtime dependencies. |
| Updates and configuration | `aerocore-browser-updater`, `manifest.yaml`, distribution and update source settings, controller mappings, and UI assets. |
| Desktop and Steam | Desktop entry, application icons, `aerocore-steam-shortcut`, and Steam cover, header, preview, and hero artwork. |
| Media playback | The Widevine setup script. The Widevine CDM itself is included only when available at build time. |

When Steam is running, the installer uses the host's `steamos-add-to-steam` command to add a missing shortcut without restarting Steam. When Steam is closed, the installer can register the shortcut directly in `shortcuts.vdf`.

### Headless installation

Run the AppImage as the Steam user. `--headless` skips the graphical installer and desktop notifications. It needs neither a display nor an interactive terminal. Steam shortcut registration still requires a Steam user profile and, for a new shortcut while Steam is running, access to the running client.

```bash
image=./AeroCore-Browser-zh-CN-x86_64.AppImage
chmod +x "$image"
"$image" --help
"$image" --check
"$image" --headless
```

The last command installs, upgrades, or reinstalls the bundled version. To choose a different location, append `--install-dir "/absolute/path"` to each headless command. Use a dedicated directory. Running `"$image" --headless --uninstall` removes the entire installation directory and its shortcuts. Close Steam first. Headless uninstall refuses to stop a running Steam client.

`--check` runs without a GUI and makes no changes. It also works as `--headless --check`. It prints one `key=value` pair per line for `installed`, `version`, `action`, and `install_dir`. The action is `install`, `upgrade`, `reinstall`, or `blocked`. A successful query returns zero even when a downgrade would be blocked.

Progress goes to stdout and errors go to stderr. Exit code `0` means success, `2` indicates invalid arguments, and `3` indicates a refused downgrade. Treat other nonzero codes as failures.

### Release files

Build either variant with `PACKAGE_VARIANT`. The default is `zh-CN`. Pass the version without the leading `v`.

```bash
make package-appimage PACKAGE_VARIANT=zh-CN VERSION=0.1.0
make package-appimage PACKAGE_VARIANT=international VERSION=0.1.0
```

Each command writes three files to `dist/`.

- `AeroCore-Browser-<variant>-x86_64.AppImage` for installation.
- `AeroCore-Browser-<variant>-v<version>_linux-x86_64.tar.gz` for runtime updates.
- `AeroCore-Browser-<variant>-v<version>_linux-x86_64.tar.gz.sha256` for verifying the update archive.

On a `v*` tag push, the [release workflow](.github/workflows/build-release-appimage.yml) publishes both variants and two compatibility files for older updaters. These are a copy of the Chinese update archive named `AeroCore-Browser-v<version>_linux-x86_64.tar.gz` and its `.sha256` checksum, bringing the total to eight release assets.

## License

AeroCore Browser source code and project documentation are licensed under the [Mozilla Public License 2.0](LICENSE), unless otherwise noted. Third-party dependencies and assets retain their own licenses.
