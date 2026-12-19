#!/usr/bin/env python3
"""tools/check.py: offline checks for SimpleCDMKeybinds (no game needed).

1. TOC: Interface 16001, Version set, every listed file present and every addon .lua listed.
2. Every addon file compiles in real Lua 5.1 (lupa), the game's Lua version.
3. Runtime: tests/core_test.lua drives Core.lua against a fake client in Lua 5.1.
4. The release zip layout.

Usage: python3 tools/check.py      (exit code 1 on any problem)
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAME = "SimpleCDMKeybinds"
ADDON = os.path.join(ROOT, NAME)

try:
    import lupa.lua51 as lupa_mod
except ImportError:  # pragma: no cover
    try:
        import lupa as lupa_mod
    except ImportError:
        sys.exit("needs lupa: python3 -m pip install --user lupa")

problems = []


def expect(cond, msg):
    if not cond:
        problems.append(msg)
    return cond


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def toc():
    """-> (metadata {field: value}, files [relative paths with /])."""
    meta, files = {}, []
    for line in read(os.path.join(ADDON, NAME + ".toc")).splitlines():
        line = line.strip()
        m = re.match(r"^## ([\w-]+): (.*)$", line)
        if m:
            meta[m.group(1)] = m.group(2).strip()
        elif line and not line.startswith("#"):
            files.append(line.replace("\\", "/"))
    return meta, files


def version():
    return toc()[0]["Version"]


def build_zip(dist=None):
    """dist/SimpleCDMKeybinds-v<version>.zip with SimpleCDMKeybinds/ at the top (unzip straight into AddOns)."""
    import zipfile
    dist = dist or os.path.join(ROOT, "dist")
    os.makedirs(dist, exist_ok=True)
    path = os.path.join(dist, f"{NAME}-v{version()}.zip")
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for dirpath, dirs, files in os.walk(ADDON):
            dirs.sort()
            for fn in sorted(files):
                if fn.startswith("."):
                    continue
                full = os.path.join(dirpath, fn)
                z.write(full, os.path.relpath(full, ROOT))
        z.write(os.path.join(ROOT, "LICENSE"), f"{NAME}/LICENSE")
    return path


def check_toc():
    meta, files = toc()
    expect(meta.get("Interface") == "16001", f"TOC: Interface is {meta.get('Interface')}, expected 16001")
    expect(re.match(r"^\d+\.\d+\.\d+$", meta.get("Version", "")), "TOC: Version missing or not x.y.z")
    for rel in files:
        expect(os.path.isfile(os.path.join(ADDON, rel)), f"TOC: {rel} listed but missing")
    for fn in os.listdir(ADDON):
        if fn.endswith(".lua"):
            expect(fn in files, f"TOC: {fn} exists but isn't listed")


def check_compile():
    lua = lupa_mod.LuaRuntime(unpack_returned_tuples=True)
    compile_error = lua.eval("function(src, name) local _, err = loadstring(src, name) return err end")
    for rel in toc()[1]:
        if rel.endswith(".lua"):
            err = compile_error(read(os.path.join(ADDON, rel)), "@" + rel)
            expect(err is None, f"compile {rel}: {err}")


def check_runtime():
    lua = lupa_mod.LuaRuntime(unpack_returned_tuples=True)
    cwd = os.getcwd()
    os.chdir(ROOT)
    try:
        lua.execute('dofile("tests/core_test.lua")')
    except lupa_mod.LuaError as e:
        problems.append(f"tests/core_test.lua: {e}")
    finally:
        os.chdir(cwd)


def check_zip():
    import tempfile
    import zipfile
    with tempfile.TemporaryDirectory() as tmp:
        with zipfile.ZipFile(build_zip(tmp)) as z:
            names = z.namelist()
    tops = {n.split("/")[0] for n in names}
    expect(tops == {NAME}, f"zip: top-level folders {sorted(tops)}")
    expect(f"{NAME}/{NAME}.toc" in names, "zip: TOC missing")
    expect(f"{NAME}/LICENSE" in names, "zip: LICENSE missing")
    for rel in toc()[1]:
        expect(f"{NAME}/{rel}" in names, f"zip: {rel} missing")


def main():
    check_toc()
    check_compile()
    if not problems:
        check_runtime()
        check_zip()
    for p in problems:
        print("FAIL", p)
    if problems:
        print(f"\n{len(problems)} problem(s)")
        sys.exit(1)
    print("all checks passed")


if __name__ == "__main__":
    main()
