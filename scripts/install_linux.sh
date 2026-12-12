#!/usr/bin/env bash
set -euo pipefail
SOURCE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/certifications/app"
BIN_DIR="$HOME/.local/bin"
DESKTOP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
[[ -x "$SOURCE_DIR/certifications" ]] || { echo 'Run this installer from the extracted application folder.' >&2; exit 2; }
mkdir -p "$INSTALL_DIR" "$BIN_DIR" "$DESKTOP_DIR"
cp -a "$SOURCE_DIR/." "$INSTALL_DIR/"
ln -sfn "$INSTALL_DIR/certifications" "$BIN_DIR/certifications"
python3 - "$INSTALL_DIR" "$DESKTOP_DIR" <<'PYCODE'
import pathlib,sys
root=pathlib.Path(sys.argv[1]); desktop=pathlib.Path(sys.argv[2])
escaped=str(root/'certifications').replace('\\','\\\\').replace('"','\\"').replace('`','\\`').replace('$','\\$')
(desktop/'com.asodya.certifications.desktop').write_text('[Desktop Entry]\nType=Application\nName=Certifications\nComment=Create and take study quizzes\nExec="'+escaped+'"\nIcon='+str(root/'icon.png')+'\nTerminal=false\nCategories=Education;\n')
PYCODE
printf 'Installed Certifications. Start it from your applications menu.\n'
