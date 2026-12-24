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

# //Midnight Adjustment - patch the release-only flight library without maintaining a stale copy.
flight = Path("ForeverAuras/Libs/LibAdvFlyable-1.1/LibAdvFlight-1.1.lua")
source = flight.read_text(encoding="utf-8-sig")
for old, new in [
    ("State.Heading = heading and", "State.Heading = not issecretvalue(heading) and heading and"),
    ("if not vigorChargeInfo or issecretvalue(vigorChargeInfo.currentCharges) then",
     "if not vigorChargeInfo or hasanysecretvalues(vigorChargeInfo.currentCharges, vigorChargeInfo.maxCharges) then"),
]:
    check(source.count(old) == 1, "Upstream flight library changed. Review the Retail guard before publishing.")
    source = source.replace(old, "-- //Midnight Adjustment - guard protected flight data.\n    " + new)
flight.write_bytes(source.encode())

# //Midnight Adjustment - validate load paths against the actual ZIP contents.
files = {p.as_posix(): p for folder in folders for p in Path(folder).rglob("*")
         if p.is_file() and p.name not in {"AGENTS.md", "desktop.ini", ".DS_Store"}}
def visit(name):
    check(name in files, "Missing addon dependency " + name)
    if not name.endswith((".xml", ".toc")):
        return
    text = files[name].read_text(encoding="utf-8-sig")
    if name.endswith(".toc"):
        check("## Interface: 120107" in text and version_pattern.search(text).group(1) == version, name)
        children = [s.strip() for s in text.splitlines() if s.strip() and not s.strip().startswith("#")]
    else:
        children = re.findall(r'<(?:Script|Include)\s+file="([^"]+)"', re.sub(r"<!--.*?-->", "", text, flags=re.S))
    for child in children:
        visit((PurePosixPath(name).parent / child.replace("\\", "/")).as_posix())
for folder in folders:
    visit(folder + "/" + folder + ".toc")
with ZipFile("MidnightAuras.zip", "w", ZIP_DEFLATED, compresslevel=7) as bundle:
    for name, path in sorted(files.items()):
        bundle.write(path, name)
    bundle.write("MIDNIGHT.md", "ForeverAuras/MIDNIGHT.md")
with ZipFile("MidnightAuras.zip") as bundle:
    check(bundle.testzip() is None, "Damaged ZIP")
    print(version, len(bundle.namelist()), "files")
