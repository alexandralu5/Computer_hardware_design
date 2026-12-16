#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ ${1:-test} != synth ]]; then source env.sh; fi
export PYTHONPATH="$PWD/tests${PYTHONPATH:+:$PYTHONPATH}"
mkdir -p build results
python3 assembler.py
cmp programs/manual.bin images/mode.bin
case ${1:-test} in
 test)
   for app in MODE COMPILED GATES MAZE; do
     echo "==== $app ===="
     iverilog -g2005 -D"$app" -s tb -o build/test.vvp rtl/*.v tests/tb.v
     vvp build/test.vvp | tee "results/$app.log"
   done
   iverilog -g2005 -s units -o build/units.vvp rtl/*.v tests/units.v
   vvp build/units.vvp | tee results/units.log ;;
 play|stress|smoke) python3 simulate.py "$1" ;;
 synth) bash synth.sh ;;
 *) echo "test | play | smoke | stress | synth"; exit 1 ;;
esac
