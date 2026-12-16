#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source env.sh
mkdir -p build results

# Поддерживаются системный nextpnr и версия из пакета YoWASP.
pnr=nextpnr-ice40
if ! command -v "$pnr" >/dev/null; then
    pnr=yowasp-nextpnr-ice40
fi
if ! command -v "$pnr" >/dev/null; then
    echo "Install nextpnr-ice40 or yowasp-nextpnr-ice40 (README.md, section 4)." >&2
    exit 1
fi

# Полные логи остаются в build/. В публикуемых копиях скрываем локальные пути.
publish_log() {
    python3 - "$1" <<'PY'
from pathlib import Path
import sys

name = sys.argv[1]
log = (Path("build") / name).read_text(encoding="utf-8", errors="replace")
log = log.replace(str(Path.cwd()) + "/", "./").replace(str(Path.home()) + "/", "~/")
(Path("results") / name).write_text(log, encoding="utf-8")
PY
}

yosys -l build/yosys.log -p 'read_verilog rtl/*.v; synth_ice40 -top soc_top -json build/chip.json; check; stat' > build/synthesis.txt
publish_log yosys.log
"$pnr" --hx8k --package ct256 --json build/chip.json --asc build/chip.asc \
    --pcf-allow-unconstrained --freq 10 --seed 9 >build/timing.log 2>&1
publish_log timing.log
grep 'Max frequency' results/timing.log | tail -1
