# //Midnight Adjustment - rename the installed modules without moving upstream source files.
import re

OLD = "ForeverAuras"
NEW = "Fae_MidnightAuras"
MODULES = {OLD + part: NEW + part for part in ("", "Archive", "Options", "ModelPaths", "Templates")}
SAVED = {OLD + part: NEW + part for part in ("Saved", "OptionsSaved", "Archive")}
MEDIA = re.compile(r"(?i)(\bAddOns[\\/]+)ForeverAuras(?=[\\/])")
CALL = re.compile(r"""(C_AddOns\.\w+\(\s*|local ADDON_NAME\s*=\s*|event == "ADDON_LOADED" and name == )(["'])(ForeverAuras\w*)\2""")
VARIABLE = re.compile(r"\b(" + "|".join(SAVED) + r")\b")
MARK = "//Midnight Adjustment - installed module names, media paths and saved data."


def installed(path):
    folder, rest = path.split("/", 1)
    target = MODULES[folder]
    if rest == folder + ".toc":
        rest = target + ".toc"
    return target + "/" + rest


def convert(path, raw):
    # //Midnight Adjustment - retain public Lua APIs, user bindings and chat protocol identifiers.
    if not path.endswith((".toc", ".lua", ".xml")) or "/Libs/" in path:
        return raw
    text = raw.decode("utf-8-sig")
    out = MEDIA.sub(lambda m: m[1] + NEW, text)
    if path.endswith(".toc"):
        out = re.sub(r"^## (?:Dependencies|RequiredDeps|OptionalDeps|Globe-Main|Globe-Post|SavedVariables(?:PerCharacter)?):.*$",
                     lambda m: m[0].replace(OLD, NEW), out, flags=re.M)
        out = "# " + MARK + "\n" + out
    elif path.endswith(".lua"):
        out = CALL.sub(lambda m: m[1] + m[2] + MODULES.get(m[3], m[3]) + m[2], out)
        out = VARIABLE.sub(lambda m: SAVED[m[0]], out)
        if path.endswith("/AuraEnvironment.lua"):
            # //Midnight Adjustment - block both namespaces from custom aura code.
            key = "  Fae_MidnightAurasSaved = true,"
            if out.count(key) != 1:
                raise ValueError("Review the upstream aura environment block list")
            out = out.replace(key, """  -- //Midnight Adjustment - protect both the original and renamed settings.
  ForeverAurasSaved = true,
  ForeverAurasOptionsSaved = true,
  ForeverAurasArchive = true,
  Fae_MidnightAurasArchive = true,
""" + key)
        if out != text:
            out = "-- " + MARK + "\n" + out
    elif out != text:
        out = "<!-- " + MARK + " -->\n" + out
    return raw if out == text else out.encode()
