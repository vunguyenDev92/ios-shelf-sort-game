#!/usr/bin/env python3

import json
import pathlib
import re
import sys

TEST_TARGETS = (
    ("BaseCoreTests", True),
    ("BaseDataTests", True),
    ("BaseUITests", True),
    ("ShelfSortUITests", False),
)

repository_root = pathlib.Path(__file__).resolve().parent.parent
project_file = repository_root / "ShelfSort.xcodeproj" / "project.pbxproj"
test_plan_file = repository_root / "ShelfSort.xctestplan"

if not project_file.is_file():
    print(f"error: generated project is missing: {project_file}", file=sys.stderr)
    raise SystemExit(1)

project_contents = project_file.read_text(encoding="utf-8")
test_targets = []

for target_name, parallelizable in TEST_TARGETS:
    pattern = re.compile(
        rf"^\s*([0-9A-F]{{24}}) /\* {re.escape(target_name)} \*/ = "
        rf"\{{\s*isa\s*=\s*PBXNativeTarget;",
        re.MULTILINE,
    )
    matches = pattern.findall(project_contents)
    if len(matches) != 1:
        print(
            f"error: expected one generated target named {target_name}, found {len(matches)}.",
            file=sys.stderr,
        )
        raise SystemExit(1)

    test_targets.append(
        {
            "parallelizable": parallelizable,
            "target": {
                "containerPath": "container:ShelfSort.xcodeproj",
                "identifier": matches[0],
                "name": target_name,
            },
        }
    )

test_plan = {
    "configurations": [
        {
            "id": "EF19B5FB-86BE-42B6-A9C9-84462A62B534",
            "name": "Default",
            "options": {},
        }
    ],
    "defaultOptions": {
        "codeCoverage": True,
        "environmentVariableEntries": [
            {
                "key": "SHELF_SORT_TESTING",
                "value": "1",
                "isEnabled": True,
            }
        ],
        "testTimeoutsEnabled": True,
    },
    "testTargets": test_targets,
    "version": 1,
}

rendered = json.dumps(test_plan, indent=2) + "\n"
if not test_plan_file.is_file() or test_plan_file.read_text(encoding="utf-8") != rendered:
    test_plan_file.write_text(rendered, encoding="utf-8")

print("Updated ShelfSort.xctestplan with generated test target identifiers.")
