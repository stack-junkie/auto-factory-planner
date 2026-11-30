"""Run the test set: every draft in a folder, in a headless game, and print a table.

    python scripts/run_test_set.py CASES_FOLDER FACTORIO_EXE [--only NAME] [--record] [--mod MOD_FOLDER]

CASES_FOLDER holds one <name>.json per draft plus the save it names (kept outside Git).
Each draft runs in its own folder under CASES_FOLDER/_runs. The runner installs the
planner mod, the test bridge (scripts/test_bridge) and a stub (scripts/test_migrate) that
carries the settings the saves hold under the old mod name, starts the game with
--benchmark, and reads script-output/tfp-test/result.json from the bridge.
Baselines live in scripts/test_set_baselines.json.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BRIDGE = Path(__file__).resolve().parent / "test_bridge"
MIGRATE = Path(__file__).resolve().parent / "test_migrate"
BASELINES = Path(__file__).resolve().parent / "test_set_baselines.json"
GAME_MODS = ["base", "elevated-rails", "quality", "space-age"]
RATE_FLOOR = 0.95
TIME_LIMIT = 2.0
TICKS_PER_MINUTE = 3600
RESULT = Path("script-output") / "tfp-test" / "result.json"


def load_baselines():
    return json.loads(BASELINES.read_text()) if BASELINES.exists() else {}


def discover(folder, only):
    drafts = []
    for path in sorted(folder.glob("*.json")):
        data = json.loads(path.read_text())
        data.setdefault("name", path.stem)
        data["_save"] = folder / data["save"]
        if only and data["name"] not in only:
            continue
        drafts.append(data)
    return drafts


def prepare(draft, run, mod_source, game_root):
    if run.exists():
        shutil.rmtree(run)
    mods = run / "mods"
    mods.mkdir(parents=True)
    version = json.loads((mod_source / "info.json").read_text())["version"]
    shutil.copytree(mod_source, mods / f"tight-factory-planner_{version}")
    bridge = mods / "tfp-project-tests_0.0.1"
    shutil.copytree(BRIDGE, bridge)
    case = {k: v for k, v in draft.items() if not k.startswith("_")}
    (bridge / "case.lua").write_text("return [=====[" + json.dumps(case) + "]=====]\n")
    shutil.copytree(MIGRATE, mods / "auto-factory-planner_0.0.1")
    names = [m for m in GAME_MODS if (game_root / "data" / m / "info.json").exists()]
    names += ["tight-factory-planner", "tfp-project-tests", "auto-factory-planner"]
    (mods / "mod-list.json").write_text(json.dumps({"mods": [{"name": n, "enabled": True} for n in names]}))
    (run / "config.ini").write_text(
        "[path]\nread-data=__PATH__system-read-data__\nwrite-data=" + run.as_posix() + "\n")
    save = run / "case.zip"
    shutil.copyfile(draft["_save"], save)
    return save


def stop(process):
    if process.poll() is None:
        subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], capture_output=True)
        process.wait()


def play(draft, run, save, exe, timeout):
    result_file = run / RESULT
    command = [str(exe), "--config", str(run / "config.ini"), "--mod-directory", str(run / "mods"),
               "--benchmark", str(save), "--benchmark-ticks", "100000000", "--benchmark-runs", "1",
               "--disable-audio"]
    with open(run / "stdout.txt", "w") as out, open(run / "stderr.txt", "w") as err:
        process = subprocess.Popen(command, stdout=out, stderr=err, cwd=str(Path(exe).parent))
        started = time.time()
        try:
            while True:
                if result_file.exists():
                    try:
                        return json.loads(result_file.read_text())
                    except ValueError:
                        pass  # still being written
                if process.poll() is not None and not result_file.exists():
                    return {"status": "failed", "error": "game exited without a result, see " + str(run / "factorio-current.log")}
                if time.time() - started > timeout:
                    return {"status": "failed", "error": f"no result after {timeout} s"}
                time.sleep(1)
        finally:
            stop(process)


def rates(result):
    """Measured items per minute for each target of the draft."""
    minutes = result["window_ticks"] / TICKS_PER_MINUTE
    rows = []
    for target in result.get("targets", []):
        item = target["key"].split(":", 1)[1]
        rows.append((item, target["rate"], result.get("out", {}).get(item, 0) / minutes))
    return rows


def judge(result, baseline, recording=False):
    """Return the list of reasons this draft fails."""
    if result.get("status") != "ok":
        return [f"did not build ({result.get('stage', '?')}: {result.get('error')})"]
    problems = []
    if baseline is None:
        if not recording:
            problems.append("no baseline, run with --record")
    else:
        blocks, base_blocks = result.get("city_blocks"), baseline.get("city_blocks")
        area = result["width"] * result["height"]
        base_area = baseline["width"] * baseline["height"]
        if blocks is not None and base_blocks is not None and blocks > base_blocks:
            problems.append(f"{blocks} city blocks, baseline {base_blocks}")
        elif (blocks == base_blocks) and area > base_area:
            problems.append(f"area {area}, baseline {base_area}")
        if result["calc_ticks"] > TIME_LIMIT * baseline["calc_ticks"]:
            problems.append(f"Calculate {result['calc_ticks']} ticks, baseline {baseline['calc_ticks']}")
    for item, target, measured in rates(result):
        if measured < RATE_FLOOR * target:
            problems.append(f"{item} {measured:.1f}/min, target {target:g}")
    return problems


def table(rows):
    header = ["Draft", "Size", "Blocks", "Entities", "Calc ticks", "Target/min", "Measured/min", "Result"]
    lines = [header]
    for name, result, problems in rows:
        verdict = "FAIL" if problems else "ok"
        if result.get("status") != "ok":
            lines.append([name, "-", "-", "-", str(result.get("calc_ticks", "-")), "-", "-", verdict])
            continue
        size = f"{result['width']:g}x{result['height']:g}"
        first = True
        for item, target, measured in rates(result) or [("-", 0, 0)]:
            lines.append([name if first else "", size if first else "", str(result.get("city_blocks")) if first else "",
                          str(result["entities"]) if first else "", str(result["calc_ticks"]) if first else "",
                          f"{item} {target:g}", f"{measured:.1f}", verdict if first else ""])
            first = False
    widths = [max(len(line[i]) for line in lines) for i in range(len(header))]
    return "\n".join("  ".join(cell.ljust(widths[i]) for i, cell in enumerate(line)).rstrip() for line in lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("cases", type=Path, help="folder with the test set drafts (outside Git)")
    parser.add_argument("factorio", type=Path, help="path to factorio.exe")
    parser.add_argument("--only", action="append", help="run only this draft (repeatable)")
    parser.add_argument("--record", action="store_true", help="store this run's numbers as the baseline of the drafts run")
    parser.add_argument("--mod", type=Path, default=ROOT / "mod", help="planner mod folder to install (default: mod/)")
    parser.add_argument("--warmup", type=float, help="warm-up minutes for every draft run (default: the draft file, else 30)")
    parser.add_argument("--window", type=float, help="measuring window minutes for every draft run (default: the draft file, else 30)")
    parser.add_argument("--timeout", type=int, default=7200, help="seconds allowed per draft")
    args = parser.parse_args()

    cases = args.cases.resolve()
    exe = args.factorio.resolve()
    game_root = exe.parent.parent.parent
    drafts = discover(cases, args.only)
    for draft in drafts:
        if args.warmup is not None:
            draft["warmup_minutes"] = args.warmup
        if args.window is not None:
            draft["window_minutes"] = args.window
    if not drafts:
        sys.exit("No drafts found in " + str(cases))
    baselines = load_baselines()
    rows = []
    for draft in drafts:
        name = draft["name"]
        print(f"running {name} ...", file=sys.stderr, flush=True)
        run = cases / "_runs" / name
        save = prepare(draft, run, args.mod.resolve(), game_root)
        result = play(draft, run, save, exe, args.timeout)
        rows.append((name, result, judge(result, baselines.get(name), args.record)))
        if args.record and result.get("status") == "ok":
            baselines[name] = {k: result[k] for k in ("city_blocks", "width", "height", "entities", "calc_ticks")}
            BASELINES.write_text(json.dumps(baselines, indent=2, sort_keys=True) + "\n")
    print(table(rows))
    failed = [(name, problems) for name, _, problems in rows if problems]
    if args.record:
        print("baselines recorded in " + str(BASELINES))
        return 0 if all(r.get("status") == "ok" for _, r, _ in rows) else 1
    for name, problems in failed:
        for problem in problems:
            print(f"FAIL {name}: {problem}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
