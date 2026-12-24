-- Modified for ForeverAuras, 2026-10-23.
-- Modifications Copyright (C) 2026 ForeverAuras. Licensed under the GNU GPL v2 (see LICENSE).
-- This file is only for base functions that work differently or are deprecated in some versions of wow

if not WeakAuras.IsLibsOK() then return end
---@type string
local AddonName = ...
---@class Private
local Private = select(2, ...)

if GetSpellInfo then
  Private.ExecEnv.GetSpellInfo = GetSpellInfo
  Private.ExecEnv.GetSpellName = GetSpellInfo
else
  Private.ExecEnv.GetSpellInfo = function(spellID)
    if not spellID then
      return nil
    end
    local spellInfo = C_Spell.GetSpellInfo(spellID)
    if spellInfo then
      return spellInfo.name, nil, spellInfo.iconID, spellInfo.castTime, spellInfo.minRange, spellInfo.maxRange, spellInfo.spellID, spellInfo.originalIconID
    end
  end
  Private.ExecEnv.GetSpellName = C_Spell.GetSpellName
end

-- Spell name and info lookups are slow on this client and are repeated by
-- every cooldown trigger on each update. Results are cached until the
-- player's spells change (a name can then resolve to another rank).
do
  local infoCache, nameCache = {}, {}
  local GetSpellInfoRaw, GetSpellNameRaw = Private.ExecEnv.GetSpellInfo, Private.ExecEnv.GetSpellName
  local function Cacheable(key)
    return (type(key) == "number" or type(key) == "string") and not issecretvalue(key)
  end
  Private.ExecEnv.GetSpellInfo = function(spell)
    -- //Midnight Adjustment - guard spell or cross-realm identity data.
    if issecretvalue(spell) then return nil end
    if not Cacheable(spell) then
      if not issecretvalue(spell) and spell == nil then return nil end
      return GetSpellInfoRaw(spell)
    end
    local entry = infoCache[spell]
    if entry == nil then
      local name, rank, icon, castTime, minRange, maxRange, id, originalIcon = GetSpellInfoRaw(spell)
      -- A miss is not cached: spell data loads lazily on this client, and a
      -- spell asked for before its data arrived answered nil once, not for good.
      if name ~= nil then
        infoCache[spell] = {name, rank, icon, castTime, minRange, maxRange, id, originalIcon}
      end
      return name, rank, icon, castTime, minRange, maxRange, id, originalIcon
    end
    return entry[1], entry[2], entry[3], entry[4], entry[5], entry[6], entry[7], entry[8]
  end
  Private.ExecEnv.GetSpellName = function(spell)
    -- //Midnight Adjustment - guard spell or cross-realm identity data.
    if issecretvalue(spell) then return nil end
    if not Cacheable(spell) then
      if not issecretvalue(spell) and spell == nil then return nil end
      return GetSpellNameRaw(spell)
    end
    local name = nameCache[spell]
    if name == nil then
      name = GetSpellNameRaw(spell)
      -- A miss is not cached (see GetSpellInfo above).
      if name ~= nil then nameCache[spell] = name end
    end
    return name
  end
  local invalidate = CreateFrame("Frame")
  -- Registered one by one in protected calls: an event unknown to this client
  -- must not abort the rest of this file.
  for _, event in ipairs({"SPELLS_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED"}) do
    pcall(invalidate.RegisterEvent, invalidate, event)
  end
  invalidate:SetScript("OnEvent", function()
    wipe(infoCache)
    wipe(nameCache)
  end)
  -- ForeverAuras: /fa loadmem clears the caches as SPELLS_CHANGED does, to
  -- measure the load scan that follows that event.
  Private.ExecEnv.WipeSpellCaches = function()
    wipe(infoCache)
    wipe(nameCache)
  end
end

if GetSpellTexture then
  Private.ExecEnv.GetSpellIcon = GetSpellTexture
else
  Private.ExecEnv.GetSpellIcon = C_Spell.GetSpellTexture
end

if IsUsableSpell then
  Private.ExecEnv.IsUsableSpell = IsUsableSpell
else
  Private.ExecEnv.IsUsableSpell = C_Spell.IsSpellUsable
end

-- Queued Action uses the supported spell API; unreadable results never enter trigger logic.
function Private.ExecEnv.IsQueuedSpell(spell)
  local query = tonumber(spell) or spell
  if query == nil or query == "" or query == 0 then return false end
  local current = C_Spell and C_Spell.IsCurrentSpell or IsCurrentSpell
  if not current then return false end
  local value = current(query)
  if issecretvalue and issecretvalue(value) then return false end
  return type(value) == "boolean" and value or false
end

if C_SpecializationInfo and C_SpecializationInfo.GetSpecialization then
  Private.ExecEnv.GetSpecialization = C_SpecializationInfo.GetSpecialization
else
  Private.ExecEnv.GetSpecialization = GetSpecialization
end
if C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo then
  Private.ExecEnv.GetSpecializationInfo = C_SpecializationInfo.GetSpecializationInfo
else
  Private.ExecEnv.GetSpecializationInfo = GetSpecializationInfo
end
if C_SpecializationInfo and C_SpecializationInfo.GetNumSpecializationsForClassID then
  Private.ExecEnv.GetNumSpecializationsForClassID = C_SpecializationInfo.GetNumSpecializationsForClassID
else
  Private.ExecEnv.GetNumSpecializationsForClassID = GetNumSpecializationsForClassID
end
do
  Private.ExecEnv.GetSpecializationInfoForClassID = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfoForClassID) or GetSpecializationInfoForClassID
end

if C_SpecializationInfo and C_SpecializationInfo.GetTalentInfo then
  do
    -- Adapt Blizzard's deprecated talent query to the tuple expected by the trigger engine.
    Private.ExecEnv.GetTalentInfo = function(tabIndex, talentIndex, isInspect, isPet, groupIndex)
      -- Note: tabIndex, talentIndex, and isPet are not supported parameters in 5.5.x and onward.
      local numColumns = 3
      local talentInfoQuery = {}
      talentInfoQuery.tier = math.ceil(talentIndex / numColumns)
      talentInfoQuery.column = talentIndex % numColumns
      talentInfoQuery.groupIndex = groupIndex
      talentInfoQuery.isInspect = isInspect
      talentInfoQuery.target = nil
      local talentInfo = C_SpecializationInfo.GetTalentInfo(talentInfoQuery)
      if not talentInfo then
        return nil
      end

      -- Note: rank, maxRank, meetsPrereq, previewRank, meetsPreviewPrereq, isExceptional, and hasGoldBorder are not supported outputs in 5.5.x and onward.
      -- They have default values not reflective of actual system state.
      -- selected, available, spellID, isPVPTalentUnlocked, known, and grantedByAura are new supported outputs in 5.5.x and onward.
      return talentInfo.name, talentInfo.icon, talentInfo.tier, talentInfo.column, talentInfo.selected and talentInfo.rank or 0,
        talentInfo.maxRank, talentInfo.meetsPrereq, talentInfo.previewRank,
        talentInfo.meetsPreviewPrereq, talentInfo.isExceptional, talentInfo.hasGoldBorder,
        talentInfo.talentID
    end
  end
else
  Private.ExecEnv.GetTalentInfo = GetTalentInfo
end

Private.ExecEnv.GetNumFactions = C_Reputation.GetNumFactions or GetNumFactions

Private.ExecEnv.GetFactionDataByIndex = C_Reputation.GetFactionDataByIndex or function(index)
  local name, description, standingID, barMin, barMax, barValue, atWarWith, canToggleAtWar, isHeader, isCollapsed, hasRep, isWatched, isChild, factionID, hasBonusRepGain, canSetInactive = GetFactionInfo(index)
  return {
    factionID = factionID,
    name = name,
    description = description,
    reaction = standingID,
    currentReactionThreshold = barMin,
    nextReactionThreshold = barMax,
    currentStanding = barValue,
    atWarWith = atWarWith,
    canToggleAtWar = canToggleAtWar,
    isChild = isChild,
    isHeader = isHeader,
    isHeaderWithRep = hasRep,
    isCollapsed = isCollapsed,
    isWatched = isWatched,
    hasBonusRepGain = hasBonusRepGain,
    canSetInactive = canSetInactive,
    isAccountWide = nil
  }
end

Private.ExecEnv.GetFactionDataByID = C_Reputation.GetFactionDataByID or function(ID)
  local name, description, standingID, barMin, barMax, barValue, atWarWith, canToggleAtWar, isHeader, isCollapsed, hasRep, isWatched, isChild, factionID, hasBonusRepGain, canSetInactive = GetFactionInfoByID(ID)
  return {
    factionID = factionID,
    name = name,
    description = description,
    reaction = standingID,
    currentReactionThreshold = barMin,
    nextReactionThreshold = barMax,
    currentStanding = barValue,
    atWarWith = atWarWith,
    canToggleAtWar = canToggleAtWar,
    isChild = isChild,
    isHeader = isHeader,
    isHeaderWithRep = hasRep,
    isCollapsed = isCollapsed,
    isWatched = isWatched,
    hasBonusRepGain = hasBonusRepGain,
    canSetInactive = canSetInactive,
    isAccountWide = nil
  }
end

-- GetWatchedFactionData behaves differentlly, but we only need the Id, so do a trival wrapper
if C_Reputation.GetWatchedFactionData then
  Private.ExecEnv.GetWatchedFactionId = function()
    local data = C_Reputation.GetWatchedFactionData()
    return data and data.factionID or nil
  end
else
  Private.ExecEnv.GetWatchedFactionId = function()
    return select(6, GetWatchedFactionInfo())
  end
end

Private.ExecEnv.ExpandFactionHeader = C_Reputation.ExpandFactionHeader or ExpandFactionHeader
Private.ExecEnv.CollapseFactionHeader = C_Reputation.CollapseFactionHeader or CollapseFactionHeader
Private.ExecEnv.AreLegacyReputationsShown = C_Reputation.AreLegacyReputationsShown or function() return true end
Private.ExecEnv.GetReputationSortType = C_Reputation.GetReputationSortType or function() return 0 end;

-- //Midnight Adjustment - guard spell or cross-realm identity data.
-- A unit token may now refer to someone else. Never reuse a restricted comparison.
function Private.ExecEnv.UnitIsUnit(a, b)
  if hasanysecretvalues(a, b) then return false end
  local same = UnitIsUnit(a, b)
  return not issecretvalue(same) and same or false
end

function Private.ExecEnv.UnitName(unit)
  -- //Midnight Adjustment - guard spell or cross-realm identity data.
  if issecretvalue(unit) or not unit then return end
  local name = UnitName(unit)
  if not issecretvalue(name) then return name end
end

function Private.ExecEnv.UnitFullName(unit)
  -- //Midnight Adjustment - guard spell or cross-realm identity data.
  if issecretvalue(unit) or not unit then return end
  local name, realm = UnitFullName(unit)
  if not hasanysecretvalues(name, realm) then return name, realm end
end
