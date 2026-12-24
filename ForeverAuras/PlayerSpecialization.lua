-- Copyright (C) 2026 ForeverAuras. Part of ForeverAuras, licensed under the GNU GPL v2 (see LICENSE).
-- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.
-- Retail specializations, with legacy keys for imported load conditions.
-- Catalog: Forever beta data from talentsforever.com and Wowhead talent records.
-- See SpecializationData-LICENSE.txt for sources and attribution.
if not WeakAuras.IsLibsOK() then return end
local _, Private = ...
-- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.
-- Keep the imported tree keys stable across locales. Discover new specs at login.
local FERAL, BEAR, CAT = "DRUID_FERAL_COMBAT", "DRUID_FERAL_BEAR", "DRUID_FERAL_CAT"
local keys = {
 [71]="WARRIOR_ARMS",[72]="WARRIOR_FURY",[73]="WARRIOR_PROTECTION",
 [65]="PALADIN_HOLY",[66]="PALADIN_PROTECTION",[70]="PALADIN_RETRIBUTION",
 [253]="HUNTER_BEAST_MASTERY",[254]="HUNTER_MARKSMANSHIP",[255]="HUNTER_SURVIVAL",
 [259]="ROGUE_ASSASSINATION",[260]="ROGUE_COMBAT",[261]="ROGUE_SUBTLETY",
 [256]="PRIEST_DISCIPLINE",[257]="PRIEST_HOLY",[258]="PRIEST_SHADOW",
 [262]="SHAMAN_ELEMENTAL",[263]="SHAMAN_ENHANCEMENT",[264]="SHAMAN_RESTORATION",
 [62]="MAGE_ARCANE",[63]="MAGE_FIRE",[64]="MAGE_FROST",
 [265]="WARLOCK_AFFLICTION",[266]="WARLOCK_DEMONOLOGY",[267]="WARLOCK_DESTRUCTION",
 [102]="DRUID_BALANCE",[103]=CAT,[104]=BEAR,[105]="DRUID_RESTORATION",
}
-- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.
local starter = {[1482]="MAGE",[1484]="DRUID",[1485]="HUNTER",[1486]="PALADIN",
 [1487]="PRIEST",[1488]="ROGUE",[1489]="SHAMAN",[1490]="WARLOCK",[1491]="WARRIOR"}
local trees = {
 [11582]=62,[11594]=63,[11601]=64,[11328]=102,[11347]=103,[11340]=105,
 [11372]=253,[11371]=254,[11370]=255,[11486]=65,[11541]=66,[11559]=70,
 [11608]=256,[11615]=257,[11622]=258,[11580]=259,[11573]=260,[11572]=261,
 [11326]=262,[11363]=263,[11362]=264,[11629]=265,[11636]=266,[11637]=267,
 [11650]=71,[11657]=72,[11670]=73,
}
function Private.ConvertRetailLoad(load)
  local sel = load and load.class_and_spec
  if type(sel) ~= "table" or load.use_class_and_spec == nil then return end
  local out, changed = {}, false
  local function add(raw)
    local id = tonumber(raw)
    if starter[id] then
      for spec, key in pairs(keys) do
        if key:match("^([^_]+)") == starter[id] then out[spec] = true end
      end
      changed = true
    elseif trees[id] then
      out[trees[id]] = true
      if id == 11347 then out[104] = true end
      changed = true
    elseif raw then out[raw] = true end
  end
  -- //Midnight Adjustment - rely on the active spec instead of Forever talent points.
  if load.use_class_and_spec then add(sel.single)
  else for id, active in pairs(sel.multi or {}) do if active then add(id) end end end
  if changed then
    local first = next(out)
    load.use_class_and_spec = next(out, first) == nil
    sel.single, sel.multi = first, out
  end
-- //Midnight Adjustment - rely on the active spec instead of Forever talent points.
end

-- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.
local byKey, choicesByClass = {}, {}
Private.forever_spec_types, Private.forever_specs_sorted = {}, {}
local function Readable(x) return not issecretvalue(x) end
function Private.AddRetailTree(id, class, name, label)
  local key = keys[id] or "RETAIL_" .. id
  keys[id] = key
  if byKey[key] then return end
  byKey[key] = {key, class, name}
  local list = choicesByClass[class] or {}
  choicesByClass[class] = list
  list[#list+1] = byKey[key]
  Private.forever_spec_types[key] = label
  table.insert(Private.forever_specs_sorted, key)
  if key == CAT then
    byKey[FERAL] = {FERAL, class, "Feral / Guardian"}
    Private.forever_spec_types[FERAL] = "Druid - Feral / Guardian"
    table.insert(Private.forever_specs_sorted, FERAL)
  end
-- //Midnight Adjustment - rely on the active spec instead of Forever talent points.
end
-- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.

local function PublicUnitResult(query, ...)
  local ok, value = pcall(query, ...)
  if ok and not (issecretvalue and issecretvalue(value)) and type(value) == "boolean" then
    return value
  end
end

-- A raid slot can be the player. A missing slot or a restricted comparison
-- leaves the event ambiguous, so player-only handlers still refresh.
function Private.SpecializationEventUnit(unit)
  if (issecretvalue and issecretvalue(unit)) or type(unit) ~= "string" then return "unknown" end
  if unit == "player" then return "player" end
  local same = PublicUnitResult(UnitIsUnit, unit, "player")
  if same then return "player" end
  if same == false and PublicUnitResult(UnitExists, unit) and PublicUnitResult(UnitExists, "player") then
    return "other"
  end
  return "unknown"
end

-- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.
local function ActiveKey()
  local index = Private.ExecEnv.GetSpecialization()
  if issecretvalue(index) or not index then return end
  local id = Private.ExecEnv.GetSpecializationInfo(index)
  if not issecretvalue(id) then return keys[id] end
end
-- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.
function Private.ExecEnv.ForeverSpecialization()
  -- //Midnight Adjustment - rely on the active spec instead of Forever talent points.
  local key = ActiveKey()
  if key == BEAR or key == CAT then return FERAL end
  return key
end
-- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.
function Private.UpdateFeralBuild() end
function WeakAuras.GetPlayerFeralBuild()
  -- //Midnight Adjustment - rely on the active spec instead of Forever talent points.
  local key = ActiveKey()
  if key == BEAR or key == CAT then return key end
end
-- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.
-- These selections belong to the aura test only. Real talent detection and
-- spellbook queries keep working if the character learns something mid-test.
local testSpec
local manualSpells

local function ApplySpecTest(key, knowAll, manual)
  local env = Private.ExecEnv
  if key == testSpec and knowAll == (env.testSpecTalents ~= nil) and manual == manualSpells then return true end
  local refreshKnowledge = env.testSpecSpells or knowAll or manual
  local spells, talents
  -- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.
  if knowAll then return false end
  spells = manual
  testSpec, manualSpells = key, manual
  env.testSpecSpells, env.testSpecTalents = spells, talents
  if refreshKnowledge then
    Private.ScanForLoads(nil, "FA_TEST_SPELL_KNOWLEDGE")
    Private.ScanEvents("FA_TEST_SPELL_KNOWLEDGE")
  else
    Private.ScanForLoads(nil, "FA_TEST_SPECIALIZATION")
  end
  return true
end

function Private.SetTestSpecialization(name)
  local print = WeakAuras.prettyPrint or print
  if not WeakAuras.IsLoginFinished() then
    print("Try again once your auras have finished loading.")
    return
  end
  if name == "off" then
    ApplySpecTest(nil, false)
    if Private.ClearTestSpellCooldown and Private.ClearTestSpellCooldown() then
      print("Spec, spell and cooldown tests off.")
    else
      print("Spec and spell tests off. Auras use your real specialization and spells.")
    end
    return
  end
  if name == "knowall off" then
    ApplySpecTest(testSpec, false, manualSpells)
    print("Class spell and talent test off." .. (manualSpells and " Your /fa know spells are still set." or ""))
    return
  end
  if name == "knowall" then
    -- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.
    print("Forever spell lists are unavailable on Retail. Use /fa know with individual Retail spell IDs.")
    return
  end
  -- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.
  local _, class = UnitClass("player")
  local trees = Readable(class) and choicesByClass[class]
  if not trees then
    print("Could not read your class. Try /fa spec again in a moment.")
    return
  end
  local choices = {}
  for _, entry in ipairs(trees) do
    if name == entry[3]:lower() then
      local knowAll = Private.ExecEnv.testSpecTalents ~= nil
      if not ApplySpecTest(entry[1], knowAll, manualSpells) then
        print("There is no spell list for that tree. Use /fa spec knowall off first.")
      elseif knowAll then
        print(("Testing %s with regular class spells and this tree's talents until /fa spec off or /reload."):format(entry[3]))
      else
        print(("Testing %s for aura loading until /fa spec off or /reload."):format(entry[3]))
      end
      return
    end
    choices[#choices + 1] = entry[3]
  end
  print(("Use /fa spec <name>. Your choices are %s."):format(table.concat(choices, ", ")))
end

function Private.TestKnownSpell(input)
  local print = WeakAuras.prettyPrint or print
  if input == "" then
    local ids = {}
    if manualSpells then
      for id in pairs(manualSpells) do ids[#ids + 1] = id end
      table.sort(ids)
    end
    print("Spell IDs added for testing: " .. (#ids > 0 and table.concat(ids, ", ") or "none"))
    print("Use /fa know <spell ID> to add one. /fa know off clears this list.")
    return
  end
  if not WeakAuras.IsLoginFinished() then
    print("Try again once your auras have finished loading.")
    return
  end
  local knowAll = Private.ExecEnv.testSpecTalents ~= nil
  if input == "off" then
    ApplySpecTest(testSpec, knowAll, nil)
    print("Cleared the spells added with /fa know." .. (knowAll and " The class spell and talent test is still on." or ""))
    return
  end
  local id = input:match("^%d+$") and tonumber(input)
  if not id or id < 1 or id >= 2^31 or not C_Spell.DoesSpellExist(id) then
    print("Enter a spell ID that exists in this game, for example /fa know 2061.")
    return
  end
  if not (manualSpells and manualSpells[id]) then
    local updated = {}
    if manualSpells then
      for previous in pairs(manualSpells) do updated[previous] = true end
    end
    updated[id] = true
    ApplySpecTest(testSpec, knowAll, updated)
  end
  print(("Testing spell %d as learned until /fa know off or /reload."):format(id))
end

-- "/fa spec": what the client reports per talent tab, and the tree chosen,
-- for reports of a specialization not being recognised.
function Private.PrintSpecialization()
  -- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.
  local entry = byKey[ActiveKey()]
  WeakAuras.prettyPrint("Retail specialization", entry and entry[3] or "unknown", "Test", testSpec or "off")
end

local function CurrentLoadTree()
  -- //Midnight Adjustment - use Retail specialization IDs and preserve imported filters.
  local key = testSpec or ActiveKey()
  if key == CAT or key == BEAR then return FERAL, key end
  return key
end

function Private.ExecEnv.IsForeverSpecialization(key)
  if not byKey[key] then return false end
  local tree, build = CurrentLoadTree()
  return tree == key or build == key
end

-- Multi selection: green (true) trees load the aura, red (false) trees keep
-- it from loading. With only red trees, every other tree loads.
function Private.ExecEnv.ForeverSpecLoad(positive, negative)
  local current, build = CurrentLoadTree()
  if negative[current] or negative[build] then return false end
  -- ForeverAuras (1.4.53): only a Feral Druid whose build cannot be read is
  -- held back. A character with no tree yet is not Feral, so a red Bear or
  -- Cat no longer keeps its displays from loading (1.4.52 unloaded them).
  if not build and current == FERAL and (negative[BEAR] or negative[CAT]) then return false end
  if next(positive) then return positive[current] == true or positive[build] == true end
  return next(negative) ~= nil
end
