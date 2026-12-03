"""Build the ESP32-S3 module with Espressif GCC and the Cubic Host ABI header."""
import argparse
from pathlib import Path
import subprocess
import tempfile

src = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument("--tool-bin", type=Path, required=True)
parser.add_argument("--abi-dir", type=Path, required=True)
args = parser.parse_args()
prefix = str(args.tool_bin.resolve() / "xtensa-esp32s3-elf-")
exports = {"module_query_v1", "module_create_v2", "module_luaopen_v1", "module_destroy_v1"}

with tempfile.TemporaryDirectory() as stage:
    def run(tool, *options):
        return subprocess.run([prefix + tool, *options], cwd=stage, check=True,
                              stdout=subprocess.PIPE, text=True).stdout

    run("gcc", "-Os", "-fPIC", "-fvisibility=hidden", "-ffreestanding",
        "-mtext-section-literals", "-I", str(args.abi_dir.resolve()),
        "-c", str(src / "swim.c"), "-o", "swim.o")
    (Path(stage) / "exports.map").write_text(
        "{ global: " + "; ".join(sorted(exports)) + "; local: *; };", encoding="ascii")
    run("gcc", "-nostdlib", "-shared", "-Wl,-Bsymbolic,-N,--no-undefined,--version-script=exports.map",
        "swim.o", "-lgcc", "-Wl,--exclude-libs,ALL", "-o", "swim.so")
    run("strip", "--strip-unneeded", "--remove-section=.comment",
        "--remove-section=.xt.prop", "--remove-section=.xt.lit",
        "--remove-section=.xtensa.info", "--remove-section=.got.loc", "swim.so")
    symbols = run("nm", "-D", "--defined-only", "swim.so").splitlines()
    if {line.split()[-1] for line in symbols} != exports or run("nm", "-D", "-u", "swim.so").strip():
        raise RuntimeError("Unexpected module symbols")
    dest = src.parent / "代码" / "modules" / "swim.so"
    dest.parent.mkdir(exist_ok=True)
    dest.write_bytes((Path(stage) / "swim.so").read_bytes())
    print(dest, dest.stat().st_size)
