#!/bin/bash
set -eu
cd "$(dirname "$0")"
source env.sh
# Локальные библиотеки нужны только для автономной сборки GTKWave.
if [[ -n "$tools_dir" && "$(command -v gtkwave || true)" == "$tools_dir/usr/bin/gtkwave" ]]; then
 share="$tools_dir/usr/share"
 if [[ -f "$share/tcltk/tcl8.6/init.tcl" ]]; then export TCL_LIBRARY="$share/tcltk/tcl8.6"; fi
 if [[ -f "$share/tcltk/tk8.6/tk.tcl" ]]; then export TK_LIBRARY="$share/tcltk/tk8.6"; fi
 if [[ -f "$share/glib-2.0/schemas/gschemas.compiled" ]]; then
   export GSETTINGS_SCHEMA_DIR="$share/glib-2.0/schemas"
 fi
fi
case "${1:-}" in
 mode|gates|maze) exec gtkwave "results/$1.vcd" "results/$1.gtkw" ;;
 *) echo "bash waves.sh {mode|gates|maze}" >&2; exit 2 ;;
esac
