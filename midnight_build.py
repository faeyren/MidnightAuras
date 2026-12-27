# //Midnight Adjustment - assemble all five modules with the matching upstream libraries.
# Run from the repository root with python3 midnight_build.py path/to/ForeverAuras-VERSION.zip
from pathlib import Path, PurePosixPath
from zipfile import ZipFile, ZIP_DEFLATED
import re
import sys

folders = ["ForeverAuras" + suffix for suffix in ("", "Options", "Archive", "Templates", "ModelPaths")]
version_pattern = re.compile(r"^## Version: ([0-9]+(?:\.[0-9]+){2,3})$", re.M)
version = version_pattern.search(Path("ForeverAuras/ForeverAuras.toc").read_text(encoding="utf-8-sig")).group(1)
if len(sys.argv) == 1:
    print(version)
    sys.exit(0)

def check(condition, message):
    if not condition:
        raise SystemExit(message)

# //Midnight Adjustment - import only the ignored library directory. Keep all branch code.
with ZipFile(sys.argv[1]) as upstream:
    toc = upstream.read("ForeverAuras/ForeverAuras.toc").decode("utf-8-sig").replace("\r\n", "\n")
    check(version_pattern.search(toc).group(1) == version, "Upstream version mismatch")
    for entry in upstream.infolist():
        if entry.is_dir() or not entry.filename.startswith("ForeverAuras/Libs/"):
            continue
        rel = PurePosixPath(entry.filename)
        check(".." not in rel.parts and not any(c in entry.filename for c in ("\\", ":")), "Invalid library path")
        target = Path(*rel.parts)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(upstream.read(entry))

# //Midnight Adjustment - use original library behavior on Forever, guarded reads on Retail.
flight = "ForeverAuras/Libs/LibAdvFlyable-1.1/LibAdvFlight-1.1.lua"
source = Path(flight).read_text(encoding="utf-8-sig")
for old, new in [
    ("State.Heading = heading and", "State.Heading = (isForever or not issecretvalue(heading)) and heading and"),
    ("if not vigorChargeInfo or issecretvalue(vigorChargeInfo.currentCharges) then",
     "if not vigorChargeInfo or issecretvalue(vigorChargeInfo.currentCharges) or (not isForever and issecretvalue(vigorChargeInfo.maxCharges)) then"),
]:
    check(source.count(old) == 1, "Review the updated flight library before publishing.")
    source = source.replace(old, "-- //Midnight Adjustment - guard protected flight data on Retail.\n    " + new)
source = ("-- //Midnight Adjustment - choose the flight API behavior once per session.\n"
          "local isForever = select(4, GetBuildInfo()) == 16001\n" + source)
Path(flight).write_bytes(source.encode())

# //Midnight Adjustment - generate the original Forever side from the matching release.
# Both clients read the same TOCs. Each pair runs exactly one original file body.
# Generating at package time avoids carrying a second upstream tree through merges.
files = {p.as_posix(): p.read_bytes() for folder in folders for p in Path(folder).rglob("*")
         if p.is_file() and p.name not in {"AGENTS.md", "desktop.ini", ".DS_Store"}}
def normalized(raw):
    return raw.removeprefix(b"\xef\xbb\xbf").replace(b"\r\n", b"\n")

def guarded(body, forever):
    condition = "~=" if forever else "=="
    header = ("-- //Midnight Adjustment - one implementation per client.\n"
              f"if select(4, GetBuildInfo()) {condition} 16001 then return end\n")
    return header.encode() + normalized(body)

def entries(text):
    return [line.strip().replace(chr(92), "/") for line in text.splitlines()
            if line.strip() and not line.strip().startswith("#")]

only_forever = {"ForeverAuras/SpecTestKnowledge.lua", "ForeverAuras/SpellNameData.lua"}
paired = set()
with ZipFile(sys.argv[1]) as release:
    for folder in folders:
        name = folder + "/" + folder + ".toc"
        toc = normalized(files[name]).decode()
        original = normalized(release.read(name)).decode()
        check("## Interface: 120107, 16001" in toc and version_pattern.search(toc).group(1) == version, name)
        check("## Interface: 16001" in original and entries(original) == entries(toc),
              "Upstream load order or client version changed. Review " + name)
        result = []
        for line in toc.splitlines():
            rel = line.strip().replace(chr(92), "/")
            if rel.endswith(".lua") and not rel.startswith("#"):
                path = folder + "/" + rel
                stock = release.read(path)
                if path in only_forever:
                    files[path] = guarded(stock, True)
                elif normalized(files[path]) != normalized(stock):
                    # //conditional desaturation fix - Route the four changed implementations to Forever only.
                    if path in {
                        "ForeverAuras/Conditions.lua",
                        "ForeverAuras/SecretAuraConditions.lua",
                        "ForeverAuras/SecretAuraSingle.lua",
                        "ForeverAuras/RegionTypes/Icon.lua",
                    }:
                        check(b"//conditional desaturation fix" in files[path], "Unmarked condition change in " + path)
                        stock, files[path] = files[path], stock
                    else:
                        check(b"//Midnight Adjustment" in files[path], "Unmarked source difference in " + path)
                    alt = "ForeverClient/" + rel
                    # //Midnight Adjustment //Custom change to limit zone check ticks per second.
                    # Apply the same zone block to Forever without copying Retail-only changes.
                    # files[folder + "/" + alt] = guarded(stock, True)
                    from midnight_zone import apply_zone_change
                    files[folder + "/" + alt] = guarded(apply_zone_change(path, normalized(stock)), True)
                    files[path] = guarded(files[path], False)
                    paired.add(path)
                    result.extend(["# //Midnight Adjustment - choose the matching client at load time.",
                                   alt.replace("/", chr(92))])
            result.append(line)
        files[name] = ("\n".join(result) + "\n").encode()
    check("ForeverAuras/Init.lua" in paired and "ForeverAurasOptions/Cache.lua" in paired,
          "Client startup or options routing missing")
    for path in release.namelist():
        if path.endswith(".lua") and path != flight and path not in paired | only_forever:
            check(path in files and normalized(files[path]) == normalized(release.read(path)),
                  "Unrouted Lua difference in " + path)
print("Client-specific modules:", len(paired))

# //Midnight Adjustment - validate the final generated manifests, including nested XML.
# //Midnight Adjustment - namespace only after assembling both client implementations.
from midnight_names import installed, convert, MODULES
files = {installed(path): convert(path, data) for path, data in files.items()}

def visit(name):
    check(name in files, "Missing addon dependency " + name)
    if not name.endswith((".xml", ".toc")):
        return
    text = files[name].decode("utf-8-sig")
    if name.endswith(".toc"):
        children = entries(text)
    else:
        children = re.findall(r'<(?:Script|Include)\s+file="([^"]+)"', re.sub(r"<!--.*?-->", "", text, flags=re.S))
    for child in children:
        visit((PurePosixPath(name).parent / child.replace(chr(92), "/")).as_posix())
# //Midnight Adjustment - check the actual installed folder and TOC pairs.
for folder in MODULES.values():
    visit(folder + "/" + folder + ".toc")
with ZipFile("MidnightAuras.zip", "w", ZIP_DEFLATED, compresslevel=7) as bundle:
    for name, data in sorted(files.items()):
        bundle.writestr(name, data)
    # //Midnight Adjustment - ship instructions inside the renamed core folder.
    bundle.write("MIDNIGHT.md", "Fae_MidnightAuras/MIDNIGHT.md")
with ZipFile("MidnightAuras.zip") as bundle:
    check(bundle.testzip() is None, "Damaged ZIP")
    print(version, len(bundle.namelist()), "files")
