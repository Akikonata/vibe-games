#!/usr/bin/env python3
"""Safe concurrent batch runner for Tripo3D models (resumes existing tasks, skips finished GLBs)."""
import concurrent.futures
import subprocess
import sys
from pathlib import Path

ROOT = Path("/Users/panzheng/Documents/vibe-games")
SCRIPT = Path.home() / ".gemini/config/skills/tripo-3dgen/scripts/tripo_3d.py"
PROMPT_DIR = ROOT / "tmp/cylinder-blocks/tripo"
OUT_DIR = ROOT / "games/cylinder-blocks/assets/models"

MODELS = [
    "tower_base",
    "tower_crown",
    "mascot_bear",
    "obstacle_crate",
    "obstacle_starpod",
    "obstacle_stone",
    "prop_mallet",
    "prop_bomb",
    "treasure_chest",
]


def run_one(name: str):
    out_glb = OUT_DIR / f"{name}.glb"
    task_file = OUT_DIR / f"{name}.task.json"
    prompt_file = PROMPT_DIR / f"{name}.prompt.txt"
    if out_glb.exists() and out_glb.stat().st_size > 1000:
        return (name, 0, f"SKIP (already exists: {out_glb.stat().st_size} bytes)")
    if task_file.exists():
        cmd = [sys.executable, str(SCRIPT), "resume", "--task-file", str(task_file)]
    else:
        cmd = [
            sys.executable,
            str(SCRIPT),
            "text-to-model",
            "--prompt-file",
            str(prompt_file),
            "--out",
            str(out_glb),
        ]
    proc = subprocess.run(cmd, cwd=str(ROOT), capture_output=True, text=True)
    msg = (proc.stdout or "").strip() + ("\n" + proc.stderr.strip() if proc.stderr else "")
    return (name, proc.returncode, msg[-400:])


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    ok = 0
    failed = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as ex:
        futs = {ex.submit(run_one, m): m for m in MODELS}
        for fut in concurrent.futures.as_completed(futs):
            name, rc, msg = fut.result()
            status = "OK" if rc == 0 else f"FAIL({rc})"
            print(f"[tripo-batch] {name}: {status} | {msg}", flush=True)
            if rc == 0:
                ok += 1
            else:
                failed.append(name)
    print(f"[tripo-batch] Summary: ok={ok}/{len(MODELS)}, failed={failed}", flush=True)
    return 0 if not failed else 1


if __name__ == "__main__":
    raise SystemExit(main())
