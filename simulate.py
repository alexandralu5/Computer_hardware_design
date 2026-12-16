"""Build the same Verilog SoC used by the standalone testbench."""
import os
import sys
from pathlib import Path
from cocotb_tools.runner import get_runner, get_results

root = Path.cwd()
os.environ["GAME_MODE"] = sys.argv[1]
sys.path.insert(0, str(root/"tests"))
runner = get_runner("icarus")
runner.build(sources=sorted((root/"rtl").glob("*.v")), hdl_toplevel="soc_top",
             build_dir=root/"build", always=True)
xml = runner.test(hdl_toplevel="soc_top", test_module="bridge", test_dir=root)
if get_results(xml) != (1, 0):
    raise SystemExit("Simulation failed")
