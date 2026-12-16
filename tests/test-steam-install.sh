#!/usr/bin/env bash
# Run on Linux with the path to the built aerocore-steam-shortcut.
set -euo pipefail
helper="$(realpath "${1:?Pass the built shortcut helper}")"
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
unset DISPLAY WAYLAND_DISPLAY APPDIR AEROCORE_BROWSER_VERSION CONTAINER_ID AEROCORE_INSTALL_DIR AEROCORE_STEAM_SHORTCUT_HELPER
export HOME="$tmp/home" XDG_DATA_HOME="$tmp/data with spaces"
export AEROCORE_PACKAGE_DIR="$tmp/package" AEROCORE_APPIMAGE_DIR="$tmp/package"
export db="$HOME/.local/share/Steam/userdata/1/config/shortcuts.vdf"
export launcher="$XDG_DATA_HOME/aerocore-browser/run.sh"
export fixture="$tmp/fixture" calls="$tmp/calls"
pkg="$AEROCORE_PACKAGE_DIR"
mkdir -p "$tmp/bin" "${db%/*}" "$pkg/usr/bin" "$pkg/usr/share/aerocore-browser/steam"
cp "$helper" "$pkg/usr/bin/aerocore-steam-shortcut"
touch "$pkg"/{AppRun,InstalledAppRun,run.sh,aerocore-browser}
chmod +x "$pkg"/{AppRun,InstalledAppRun,run.sh,aerocore-browser}
printf '%s\n' 'version: "1.2.3"' 'variant: "international"' >"$pkg/manifest.yaml"
echo cover >"$pkg/usr/share/aerocore-browser/steam/aerocore-browser-cover.png"
export PATH="$tmp/bin:$PATH"
for tool in kdialog zenity notify-send; do ln -s /bin/true "$tmp/bin/$tool"; done
cat >"$tmp/bin/steam" <<'SH'
#!/bin/sh
echo "Unexpected Steam invocation: $*" >>"$calls"
exit 1
SH
cat >"$tmp/bin/pgrep" <<'SH'
#!/bin/sh
exit "${status:-0}"
SH
cat >"$tmp/bin/steamos-add-to-steam" <<'SH'
#!/bin/sh
set -eu
echo "$1" >>"$calls"
grep -Fx 'Name=AeroCore Browser' "$1"
grep -Fx "Exec=\"$launcher\"" "$1"
[ -z "${fail:-}" ] || exit 1
cp "$fixture" "$db"
SH
chmod +x "$tmp/bin/"{steam,pgrep,steamos-add-to-steam}

# Produce a real binary VDF for the simulated Steam client.
status=1 bash scripts/install-built.sh
mv "$db" "$fixture"
# Steam uses Exe. Remove the other path hints to exercise Exe-only removal.
python3 - "$fixture" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
data = path.read_bytes()
for old, new in [(b"exe", b"Exe"), (b"appid", b"AppID"), (b"shortcuts", b"Shortcuts"),
                 (b"StartDir", b"OtherDir"), (b"ShortcutPath", b"OriginalPath")]:
    assert old + b"\0" in data
    data = data.replace(old + b"\0", new + b"\0", 1)
path.write_bytes(data)
PY
"$helper" --list --file "$fixture" | grep -F "AeroCore Browser -> \"$launcher\""
# An offline update with a new display name must reuse the same entry and ID.
cp "$fixture" "$tmp/offline.vdf"
"$helper" --file "$tmp/offline.vdf" --launcher "$launcher" --name Renamed
python3 - "$fixture" "$tmp/offline.vdf" <<'PY'
from pathlib import Path
import sys

before, after = (Path(name).read_bytes().lower() for name in sys.argv[1:])
assert after.count(b"\x01exe\0") == after.count(b"\x02appid\0") == 1
assert after.split(b"\x02appid\0")[1][:4] == before.split(b"\x02appid\0")[1][:4]
PY
rm -rf "$XDG_DATA_HOME" "${db%/*}/grid"
bash scripts/install-built.sh
bash appimage/install.sh
cmp "$fixture" "$db"
[[ $(wc -l <"$calls") -eq 1 && ! -e "$db.bak" ]]
grep -Fx "$XDG_DATA_HOME/applications/io.aerocore.Browser.desktop" "$calls"
grep -Fx cover "${db%/*}"/grid/*p.png

# A failed submission or process check must never fall back to editing VDF.
rm "$db"
if fail=1 bash appimage/install.sh; then exit 1; fi
if status=2 bash appimage/install.sh; then exit 1; fi
[[ ! -e "$db" && $(wc -l <"$calls") -eq 2 ]]

# Exercise the AppImage entry point without a GUI binary, display or stdin.
exec </dev/null
install -m755 appimage/AppRun "$pkg/AppRun"
install -m755 appimage/install.sh "$pkg/usr/bin/aerocore-browser-install-payload"
unset AEROCORE_APPIMAGE_DIR
for tool in kdialog zenity notify-send; do
    ln -sf "$tmp/bin/steam" "$tmp/bin/$tool"
done
rm -rf "$XDG_DATA_HOME"
app="$pkg/AppRun"
"$app" --help | grep -F -- '--headless'
"$app" --check | grep -Fx action=install
"$app" --check --install-dir "$tmp/custom path" | grep -Fx "install_dir=$tmp/custom path"
[[ ! -e "$XDG_DATA_HOME" && ! -e "$tmp/custom path" ]]
"$app" --headless --install-dir "$tmp/custom path" --check | grep -Fx "install_dir=$tmp/custom path"
AEROCORE_BROWSER_VERSION=0.0.1 "$app" --headless
AEROCORE_BROWSER_VERSION=0.0.1 "$app" --check | grep -Fx action=reinstall
"$app" --check | grep -Fx version=1.2.3
"$app" --headless --check | grep -Fx action=reinstall
"$app" --headless
echo 1.0.0 >"${launcher%/*}/.aerocore-browser-version"
"$app" --headless --check | grep -Fx action=upgrade
"$app" --headless
cmp "$fixture" "$db"

expect_exit() {
    local expected="$1" result=0
    shift
    "$app" --headless "$@" 2>"$tmp/error" || result=$?
    [[ "$result" == "$expected" && -s "$tmp/error" ]]
}

expect_exit 2 --check --uninstall
expect_exit 2 --install-dir
expect_exit 2 --unknown
expect_exit 1 --install-dir "$tmp/bin"
expect_exit 1 --uninstall
[[ -x "$launcher" ]]
echo 2.0.0 >"${launcher%/*}/.aerocore-browser-version"
"$app" --headless --check | grep -Fx action=blocked
expect_exit 3
status=1 "$app" --headless --uninstall
[[ ! -d "${launcher%/*}" && $(wc -l <"$calls") -eq 3 ]]
[[ $("$helper" --list --file "$db") == "$db" ]]
echo 'version: "invalid"' >"$pkg/manifest.yaml"
expect_exit 1
