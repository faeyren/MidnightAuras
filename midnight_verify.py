# //Midnight Adjustment - test the actual dual-client ZIP before publishing it.
import shutil
import subprocess
import sys
from pathlib import Path
from zipfile import ZipFile

# //Midnight Adjustment - validate installed copies against the corresponding upstream modules.
from midnight_names import MODULES, MEDIA, convert, installed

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
    # //Midnight Adjustment - check module identities and all three persistence namespaces.
    require({p.split("/")[0] for p in package.namelist()} == set(MODULES.values()), "Unexpected folders")
    variables = set()
    for name in tocs:
        folder = name.split("/")[0]
        require(name == folder + "/" + folder + ".toc", name)
        for line in package.read(name).decode().splitlines():
            if line.startswith("## SavedVariables: "):
                variables.add((folder, line.split(": ")[1]))
            if line.startswith(("## Dependencies:", "## Globe-Main:", "## Globe-Post:")):
                require(set(line.split(": ")[1].split(", ")) <= set(MODULES.values()), line)
    require(variables == {("Fae_MidnightAuras", "Fae_MidnightAurasSaved"),
                          ("Fae_MidnightAurasOptions", "Fae_MidnightAurasOptionsSaved"),
                          ("Fae_MidnightAurasArchive", "Fae_MidnightAurasArchive")}, variables)
    for path in package.namelist():
        if path.endswith((".lua", ".xml", ".toc")):
            require(not MEDIA.search(package.read(path).decode("utf-8-sig")), path)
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
-- //Midnight Adjustment - catch startup calls that still use an old module ID.
C_AddOns = {{GetAddOnMetadata=function(name) assert(name == 'Fae_MidnightAuras') return 'test' end,
             EnableAddOn=function(name) assert(name ~= 'ForeverAurasArchive') end}}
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
            # //Midnight Adjustment - stock TOC names remain unchanged in the upstream ZIP.
            original = next(key for key, value in MODULES.items() if value == folder)
            expected = manifest(stock, original + "/" + original + ".toc")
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
                # //Midnight Adjustment - strip only the packaging note before checking client guards.
                if body.startswith(b"-- //Midnight Adjustment - installed module names"):
                    body = body.split(b"\n", 1)[1]
                if body.startswith(b"-- //Midnight Adjustment - one implementation"):
                    head, guard, body = body.split(b"\n", 2)
                    active = forever == (entry.startswith("ForeverClient/") or
                                         entry in ("SpecTestKnowledge.lua", "SpellNameData.lua"))
                    script.append(b"assert((function()\n" + guard + b"\nreturn true end)() == "
                                  + (b"true" if active else b"nil") + b", '" + path.encode() + b"')\n")
                # //Midnight Adjustment - use WoW's installed module name for the startup check.
                if folder == "Fae_MidnightAuras" and logical in ("Init.lua", "PlayerSpecialization.lua"):
                    script.append(b"assert(loadstring([====[\n" + norm(package.read(path))
                                  + b"\n]====]))('Fae_MidnightAuras', P)\n")
                if active:
                    loaded.append(logical)
                    # //Midnight Adjustment - compare both versions after installation path mapping.
                    base = original + "/" + logical
                    # //Midnight Adjustment //Custom change to limit zone check ticks per second.
                    # Verify the original Forever body outside the marked replacement.
                    # wanted = stock.read(base) if forever else Path(base).read_bytes()
                    from midnight_zone import apply_zone_change
                    # //conditional desaturation fix - Verify the Forever changes and preserve the stock Retail versions.
                    if base in {
                        "ForeverAuras/Conditions.lua",
                        "ForeverAuras/SecretAuraConditions.lua",
                        "ForeverAuras/SecretAuraSingle.lua",
                        "ForeverAuras/RegionTypes/Icon.lua",
                    }:
                        wanted = Path(base).read_bytes() if forever else stock.read(base)
                    else:
                        wanted = apply_zone_change(base, norm(stock.read(base))) if forever else Path(base).read_bytes()
                    require(installed(base).split("/")[0] == folder, path)
                    wanted = norm(convert(base, norm(wanted)))
                    if wanted.startswith(b"-- //Midnight Adjustment - installed module names"):
                        wanted = wanted.split(b"\n", 1)[1]
                    require(body == wanted, f"{version}: wrong implementation for {path}")
            require(loaded == expected, f"{version}: unexpected module order for {toc}")
        script.append(b"assert(WeakAuras.IsLibsOK())\n")
        if forever:
            script.append(b"assert(not WeakAuras.IsRetailClient() and P.forever_spec_types.WARRIOR_ARMS and not P.ConvertRetailLoad)")
        else:
            script.append(b"assert(WeakAuras.IsRetailClient() and P.ConvertRetailLoad and P.AddRetailTree)")
        # //Midnight Adjustment //Custom change to limit zone check ticks per second.
        # Exercise the shipped registration function with a deterministic event/timer harness.
        core = "Fae_MidnightAuras/" + ("ForeverClient/" if forever else "") + "ForeverAuras.lua"
        lua = norm(package.read(core))
        start = lua.index(b"function Private.RegisterLoadEvents()")
        end = lua.index(b"\nend\n", start) + 5
        harness = Path("tests/midnight_zone.lua").read_bytes()
        script.append(harness.replace(b"-- INSERT_REGISTER_LOAD_EVENTS", lua[start:end]))
        execute(b"".join(script))
        print(version, "passed startup, client guards, module order and source verification")

with ZipFile(sys.argv[1]) as stock, ZipFile("MidnightAuras.zip") as package:
    test(stock, package)
