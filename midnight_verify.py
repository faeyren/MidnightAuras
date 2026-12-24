# //Midnight Adjustment - test the actual dual-client ZIP before publishing it.
import shutil
import subprocess
import sys
from pathlib import Path
from zipfile import ZipFile

def norm(data):
    return data.removeprefix(b"\xef\xbb\xbf").replace(b"\r\n", b"\n")

def manifest(archive, name):
    text = norm(archive.read(name)).decode()
    return [line.strip().replace(chr(92), "/") for line in text.splitlines()
            if line.strip() and not line.strip().startswith("#")]

def require(condition, detail):
    if not condition:
        raise SystemExit(detail)

# //Midnight Adjustment - compile all scripts and execute the packaged guards on both clients.
def execute(script):
    if shutil.which("lua5.1"):
        subprocess.run(["lua5.1", "-"], input=script, check=True)
    else:
        from lupa.lua51 import LuaRuntime
        LuaRuntime(encoding=None).execute(script)

def test(stock, package):
    tocs = [p for p in package.namelist() if p.endswith(".toc")]
    require(len(tocs) == 5, "Expected five modules")
    cases = []
    for name in package.namelist():
        if not name.endswith(".lua"):
            continue
        raw = norm(package.read(name))
        cases.append(b"assert(loadstring([====[\n" + raw + b"\n]====], '@" + name.encode() + b"'))\n")
    execute(b"".join(cases))

    # //Midnight Adjustment - verify load order, original bodies, startup and talent selection.
    for interface, version, project in [(16001, "1.60.1", 18), (120107, "12.1.7", 1)]:
        forever = interface == 16001
        script = [f"""
function GetBuildInfo() return "{version}", "test", "", {interface} end
WOW_PROJECT_ID = {project}
WOW_PROJECT_MAINLINE = 1
C_AddOns = {{GetAddOnMetadata=function() return 'test' end, EnableAddOn=function() end}}
LibStub = {{GetLibrary=function() return true end}}
P = {{Archivist={{}}}}
C_Timer = {{}}
function debugprofilestop() return 1 end
function CreateFrame() return {{RegisterEvent=function() end, SetScript=function() end}} end
tinsert = table.insert
""".encode()]
        for toc in tocs:
            require(b"## Interface: 120107, 16001" in package.read(toc), toc)
            folder = toc.split("/")[0]
            expected = manifest(stock, toc)
            if not forever:
                expected = [n for n in expected if n not in ("SpecTestKnowledge.lua", "SpellNameData.lua")]
            loaded = []
            for entry in manifest(package, toc):
                path = folder + "/" + entry
                logical = entry.removeprefix("ForeverClient/")
                if not entry.endswith(".lua"):
                    loaded.append(logical)
                    continue
                body = norm(package.read(path))
                active = True
                if body.startswith(b"-- //Midnight Adjustment - one implementation"):
                    head, guard, body = body.split(b"\n", 2)
                    active = forever == (entry.startswith("ForeverClient/") or
                                         entry in ("SpecTestKnowledge.lua", "SpellNameData.lua"))
                    script.append(b"assert((function()\n" + guard + b"\nreturn true end)() == "
                                  + (b"true" if active else b"nil") + b", '" + path.encode() + b"')\n")
                if folder == "ForeverAuras" and logical in ("Init.lua", "PlayerSpecialization.lua"):
                    script.append(b"assert(loadstring([====[\n" + norm(package.read(path))
                                  + b"\n]====]))('ForeverAuras', P)\n")
                if active:
                    loaded.append(logical)
                    base = folder + "/" + logical
                    wanted = stock.read(base) if forever else Path(base).read_bytes()
                    require(body == norm(wanted), f"{version}: wrong implementation for {path}")
            require(loaded == expected, f"{version}: unexpected module order for {toc}")
        script.append(b"assert(WeakAuras.IsLibsOK())\n")
        if forever:
            script.append(b"assert(not WeakAuras.IsRetailClient() and P.forever_spec_types.WARRIOR_ARMS and not P.ConvertRetailLoad)")
        else:
            script.append(b"assert(WeakAuras.IsRetailClient() and P.ConvertRetailLoad and P.AddRetailTree)")
        execute(b"".join(script))
        print(version, "passed startup, client guards, module order and source verification")

with ZipFile(sys.argv[1]) as stock, ZipFile("MidnightAuras.zip") as package:
    test(stock, package)
