# Tight Factory Planner

- Edit gameplay code in `mod/`. Factorio reads the version and dependencies from `mod/info.json`. Keep the mod ID `tight-factory-planner` and the `tfp-` prefix stable for existing saves; the mod must not share any prototype, GUI or event name with Auto Factory Planner.
- For packaged changes, bump the three-part version and add a matching section to `CHANGELOG.md`. Keep upstream attribution and credits with the package.
- Run `python scripts/release.py check` and `python scripts/release.py build`. Use a copy of the affected save for runtime checks. Exercise Calculate plan and Create blueprint for generation changes.
- Keep saves, logs, generated blueprints and release archives outside Git. Preserve the original release tags.

## Test set

- `python scripts/run_test_set.py CASES FACTORIO_EXE` runs every draft of the test set headless and prints size, city blocks, entities, Calculate ticks, target and measured output per minute. It exits non-zero when a draft fails to build, grows past its baseline (city blocks, then area), sustains under 95 percent of a target rate, or takes over twice its baseline Calculate ticks. `--only NAME` runs one draft, `--mod FOLDER` installs another copy of the mod, `--record` stores the run as the baseline, `--warmup MIN` and `--window MIN` override the warm-up and measuring minutes of every draft run.
- CASES is a folder outside Git with one `<name>.json` per draft (save file name, optional `stand_in` targets and decisions, `warmup_minutes`, `window_minutes`) next to the saves. Runs go to `CASES/_runs`.
- Baselines are in `scripts/test_set_baselines.json`. The test bridge mod in `scripts/test_bridge` is copied into each run and is not part of the packaged mod.
- Output is counted at the tagged output ports of the blueprint built on a clear surface, with the input ports fed continuously, after the warm-up, over the window.
