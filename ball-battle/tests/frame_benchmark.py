"""Compare per-frame draw work on identical simulated fights.

Run with python tests/frame_benchmark.py BASELINE_ZIP [CANDIDATE_ZIP_OR_DIRECTORY].
Pixel area counts requested rectangle area, not elapsed time or distinct pixels.
Use the paired Lua probe on the device for elapsed-time measurements.
"""
import argparse
from pathlib import Path
from zipfile import ZipFile

from lupa.lua54 import LuaRuntime

app = Path(__file__).resolve().parents[1]
probe = Path(__file__).with_suffix(".lua").read_text("utf8")


def measure(read, extended):
    lua = LuaRuntime()
    lua.globals().FRAME_BENCH_EXTENDED = extended
    lua.globals().readModule = lambda path: read(path.split("/ball_battle/")[1])
    lua.execute("""
    ops={0,0,0}
    function lv_scr_act() return 1 end
    function lv_obj_clean() end
    function lv_canvas_create() return 1 end
    function lv_canvas_fill_bg() ops[1]=ops[1]+1;ops[2]=ops[2]+76800 end
    function lv_canvas_draw_rect(c,x,y,w,h) ops[1]=ops[1]+1;ops[2]=ops[2]+w*h end
    function lv_canvas_draw_line() ops[1]=ops[1]+1 end
    function lv_canvas_draw_text() ops[1]=ops[1]+1 end
    function lv_canvas_draw_img() ops[1]=ops[1]+1;ops[3]=ops[3]+1 end
    function loadfile(path) return assert(load(readModule(path),'@'..path)) end
    local clock=0
    function millis() return clock end
    function runFrame() clock=clock+40;ops={0,0,0};frame() end
    tmr={create=function()return {
      stop=function() end,alarm=function(self,ms,flag,f) frame=f end
    } end}
    file={putcontents=function(path,s) status=s end}
    """)
    lua.execute(read("main.lua") + "\n" + probe)
    rows = []
    frame_work = []
    reported = 0
    for _ in range(1000):
        lua.globals().runFrame()
        status = lua.globals().status
        if status.startswith("FAIL"):
            raise RuntimeError(status)
        ops = lua.globals().ops
        if ops[1]:
            frame_work.append([ops[i] for i in (1, 2, 3)])
        finished = status.splitlines()[1:]
        if len(finished) > reported:
            # Omit the initial warmup render. Probe emits exactly 40 measured frames.
            n = int(finished[-1].split("frames=")[1].split()[0])
            assert len(frame_work) == n+1
            avg = [sum(col)/n for col in zip(*frame_work[-n:])]
            rows.append((finished[-1].split()[0], avg))
            reported = len(finished)
            frame_work = []
        if status.startswith("PASS"):
            return rows
    raise RuntimeError("frame probe timed out")


def benchmark(source, extended):
    if source.is_dir():
        return measure(lambda name: (source/name).read_text("utf8"), extended)
    with ZipFile(source) as archive:
        return measure(lambda name: archive.read("ball_battle/"+name).decode("utf8"), extended)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path, nargs="?", default=app/"代码")
    parser.add_argument("--extended", action="store_true", help="also measure three field-hazard matchups")
    args = parser.parse_args()
    print("Mean canvas calls | requested rectangle pixels | PNG draws per frame")
    for (case, old), (same, new) in zip(benchmark(args.baseline, args.extended),
                                        benchmark(args.candidate, args.extended)):
        assert case == same
        print(case, " | ".join(f"{x:.1f} -> {y:.1f}" for x,y in zip(old,new)))
