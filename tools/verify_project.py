#!/usr/bin/env python3
"""
PhysForge Layer-1 Automated Static Verifier.
Run from project root: `python3 tools/verify_project.py`

Checks:
1. All `res://` resource references resolve to existing files.
2. Addon isolation: `addons/physforge/` never references `res://demo/`.
3. `.tscn` integrity: `load_steps` matches ext_resource + sub_resource + 1,
   and no `CollisionShape3D` node has a `scale = ...` override.
4. Naming standards: all `class_name` declarations in `addons/physforge/` start with `PF`.
5. Regression checks from `docs/PHYSICS_GOTCHAS.md`:
   - No `.global_position.distance_to(` on joint variables (must use `get_current_world_anchor()`).
   - No unguarded `get_tree().current_scene.add_child(` without null fallback.
"""

import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
errors: list[str] = []
warnings: list[str] = []


def check_res_references() -> None:
    for path in sorted(glob.glob(os.path.join(ROOT, "**", "*"), recursive=True)):
        if not os.path.isfile(path):
            continue
        if not path.endswith((".gd", ".tscn", ".godot", ".cfg")):
            continue
        rel = os.path.relpath(path, ROOT)
        text = open(path, encoding="utf-8").read()
        for ref in re.findall(r"res://([A-Za-z0-9_./-]+)", text):
            full = os.path.join(ROOT, ref)
            if not os.path.exists(full):
                errors.append(f"[RES_MISSING] {rel} references missing file res://{ref}")
            if rel.startswith("addons/physforge/") and ref.startswith("demo/"):
                errors.append(f"[ADDON_ISOLATION] {rel} must not reference res://{ref}")


def check_tscn_integrity() -> None:
    for path in sorted(glob.glob(os.path.join(ROOT, "**", "*.tscn"), recursive=True)):
        rel = os.path.relpath(path, ROOT)
        text = open(path, encoding="utf-8").read()

        # Check load_steps
        m = re.search(r"\[gd_scene[^\]]*load_steps=(\d+)", text)
        if m:
            declared = int(m.group(1))
            ext_count = len(re.findall(r"^\[ext_resource\b", text, re.MULTILINE))
            sub_count = len(re.findall(r"^\[sub_resource\b", text, re.MULTILINE))
            expected = ext_count + sub_count + 1
            if declared != expected:
                errors.append(
                    f"[TSCN_LOAD_STEPS] {rel}: declared load_steps={declared}, expected {expected}"
                )

        # Check non-uniform scale on CollisionShape3D blocks
        blocks = re.split(r"(?=^\[node\s)", text, flags=re.MULTILINE)
        for blk in blocks:
            if 'type="CollisionShape3D"' in blk and re.search(r"^scale\s*=", blk, re.MULTILINE):
                errors.append(
                    f"[COLLIDER_SCALE] {rel}: CollisionShape3D has explicit scale override (edit shape size instead)"
                )


def check_gdscript_standards_and_gotchas() -> None:
    for path in sorted(glob.glob(os.path.join(ROOT, "**", "*.gd"), recursive=True)):
        rel = os.path.relpath(path, ROOT)
        lines = open(path, encoding="utf-8").readlines()

        if rel.startswith("addons/physforge/"):
            for idx, line in enumerate(lines, 1):
                m = re.match(r"^class_name\s+(\w+)", line)
                if m and not m.group(1).startswith("PF"):
                    errors.append(
                        f"[NAMING] {rel}:{idx}: class_name '{m.group(1)}' must start with 'PF'"
                    )

        for idx, line in enumerate(lines, 1):
            stripped = line.strip()
            if stripped.startswith("#"):
                continue
            # Regression check: stale joint.global_position distance check
            if re.search(r"\b(j|joint)\.global_position\.distance_to\(", stripped):
                errors.append(
                    f"[GOTCHA_JOINT_POS] {rel}:{idx}: Use get_current_world_anchor() instead of joint.global_position"
                )
            # Regression check: unguarded current_scene.add_child
            if "get_tree().current_scene.add_child(" in stripped:
                errors.append(
                    f"[GOTCHA_CURRENT_SCENE] {rel}:{idx}: Guard get_tree().current_scene against null before add_child()"
                )

        if len(lines) > 420:
            warnings.append(f"[FILE_LENGTH] {rel} has {len(lines)} lines (consider splitting < 350 lines)")


def main() -> int:
    check_res_references()
    check_tscn_integrity()
    check_gdscript_standards_and_gotchas()

    print("=== PhysForge Layer-1 Static Verification ===")
    if warnings:
        print(f"Warnings ({len(warnings)}):")
        for w in warnings:
            print("  WARN:", w)

    if errors:
        print(f"FAILED with {len(errors)} error(s):")
        for e in errors:
            print("  ERROR:", e)
        return 1

    print("PASSED: 0 errors! All references, scenes, naming, and physics gotcha checks are clean.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
