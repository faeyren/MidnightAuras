# //Midnight Adjustment //Custom change to limit zone check ticks per second.
# Copy only the marked zone change into the packaged Forever implementation.
# Refuse to patch an unfamiliar upstream ticker so an update cannot hide a conflict.
from pathlib import Path

MARKER = b"  -- //Midnight Adjustment //Custom change to limit zone check ticks per second. "
CORE = "ForeverAuras/ForeverAuras.lua"


def zone_change():
    source = Path(CORE).read_bytes().replace(b"\r\n", b"\n")
    start, end = MARKER + b"BEGIN", MARKER + b"END"
    if source.count(start) != 1 or source.count(end) != 1:
        raise ValueError("Expected one marked zone change")
    block = source[source.index(start):source.index(end) + len(end)]
    original = block.split(b"  --[=[\n", 1)[1].split(b"\n  ]=]", 1)[0]
    if not original.startswith(b"  C_Timer.NewTicker(0.5, function()"):
        raise ValueError("Missing original zone ticker")
    return original, block


def apply_zone_change(path, data):
    if path != CORE:
        return data
    original, block = zone_change()
    if data.count(original) != 1:
        raise ValueError("Upstream zone ticker changed. Review it before rebuilding.")
    return data.replace(original, block, 1)
