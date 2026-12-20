#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""
Validate Devicetree binding YAML schemas under upstream/bindings/.
Checks SPDX dual license, %YAML 1.2, $id, $schema, title, properties, required,
and parses every schema cleanly with PyYAML (and dt-validate if installed).
"""
import pathlib
import shutil
import subprocess
import sys

try:
    import yaml
except ImportError:
    print("[FAIL] PyYAML is required to validate DT binding YAML schemas", file=sys.stderr)
    sys.exit(1)

REPO = pathlib.Path(__file__).resolve().parent.parent
BIND_DIR = REPO / "upstream/bindings"


def main() -> None:
    schemas = sorted(BIND_DIR.rglob("*.yaml"))
    assert len(schemas) >= 4, f"Expected >= 4 DT binding schemas, found {len(schemas)}"

    for path in schemas:
        raw = path.read_text(encoding="utf-8")
        lines = raw.splitlines()
        assert lines[0] == "# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)", (
            f"{path}: missing standard DT dual SPDX header"
        )
        assert lines[1] == "%YAML 1.2", f"{path}: missing %YAML 1.2 directive"
        doc = yaml.safe_load(raw)
        assert isinstance(doc, dict), f"{path}: YAML root must be a mapping"
        for key in ("$id", "$schema", "title", "maintainers", "properties"):
            assert key in doc, f"{path}: missing required dt-schema key '{key}'"
        assert doc["$id"].startswith("http://devicetree.org/schemas/"), f"{path}: invalid $id"
        assert doc["$schema"] == "http://devicetree.org/meta-schemas/core.yaml#", f"{path}: invalid $schema"
        assert "compatible" in doc["properties"], f"{path}: properties must document 'compatible'"
        print(f"[PASS] DT binding schema valid: {path.relative_to(REPO)}")

    if shutil.which("dt-validate"):
        print("[INFO] dt-validate available; running meta-schema check")
        subprocess.check_call(["dt-validate", "-m"] + [str(p) for p in schemas])


if __name__ == "__main__":
    main()
