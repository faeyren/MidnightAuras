-- //Midnight Adjustment //Custom change to limit zone check ticks per second.
-- midnight_verify.py inserts the real packaged handler for each game client.
local Private = {callbacks = {}}
local map, ready, pending, registered, login
local reads, scans, profiles = 0, {}, 0
local secret = {}
function issecretvalue(value) return value == secret end
WeakAuras.IsLoginFinished = function() return ready end
C_Map = {GetBestMapForUnit = function(unit)
  assert(unit == "player")
  reads = reads + 1
  return map
end}
local loadFrame, unitLoadFrame = {}, {}
function loadFrame:RegisterEvent(event) registered = event end
function loadFrame:SetScript(name, fn) self[name] = fn end
unitLoadFrame.SetScript = loadFrame.SetScript
function loadFrame:HookScript(name, hook)
  local previous = self[name]
  self[name] = function(...)
    previous(...)
    hook(...)
  end
end
function Private.callbacks:RegisterCallback(event, callback)
  assert(event == "WEAKAURAS_LOGIN_COMPLETE")
  login = callback
end
function Private.StartProfileSystem() profiles = profiles + 1 end
function Private.StopProfileSystem() profiles = profiles - 1 end
function Private.ScanForLoads(_, event)
  if ready then scans[event] = (scans[event] or 0) + 1 end
end
function C_Timer.NewTicker() error("unexpected repeating zone timer") end
function C_Timer.NewTimer(delay, callback)
  assert(delay == 0.5 and not pending, "overlapping verification")
  pending = {run = callback, Cancel = function(self)
    assert(self == pending)
    pending = nil
  end}
  return pending
end
local function advance()
  local current = assert(pending, "missing delayed check")
  pending = nil
  current.run()
  assert(profiles == 0)
end
-- INSERT_REGISTER_LOAD_EVENTS
Private.RegisterLoadEvents()
assert(registered == "PLAYER_ENTERING_WORLD" and not pending and reads == 0)
loadFrame:OnEvent("PLAYER_ENTERING_WORLD")
assert(not pending and reads == 0)
map, ready = 100, true
login()
assert(reads == 1 and scans.ZONE_CHANGED == 1)
advance()
assert(reads == 2 and scans.ZONE_CHANGED == 1 and not pending)
loadFrame:OnEvent("PLAYER_LEVEL_UP")
assert(reads == 2 and not pending and scans.PLAYER_LEVEL_UP == 1)

-- //Custom change to limit zone check ticks per second. Keep same-map subzone updates.
loadFrame:OnEvent("ZONE_CHANGED_INDOORS")
assert(scans.ZONE_CHANGED_INDOORS == 1)
local old = pending
loadFrame:OnEvent("ZONE_CHANGED")
assert(pending ~= old and scans.ZONE_CHANGED == 2)
advance()
assert(not pending and scans.ZONE_CHANGED == 2)
loadFrame:OnEvent("ZONE_CHANGED_NEW_AREA")
assert(scans.ZONE_CHANGED_NEW_AREA == 1)
map = 200
advance()
assert(not pending and scans.ZONE_CHANGED == 3)
loadFrame:OnEvent("PLAYER_ENTERING_WORLD")
assert(scans.ZONE_CHANGED == 4)
advance()
assert(not pending and scans.ZONE_CHANGED == 4)

-- //Custom change to limit zone check ticks per second. Retry missing IDs, then go idle.
map = nil
loadFrame:OnEvent("PLAYER_ENTERING_WORLD")
advance()
map = secret
advance()
map = 300
advance()
assert(not pending and scans.ZONE_CHANGED == 5)
map = nil
local before = reads
loadFrame:OnEvent("PLAYER_ENTERING_WORLD")
advance()
advance()
advance()
assert(not pending and reads == before + 4 and scans.ZONE_CHANGED == 5)
map = 400
loadFrame:OnEvent("ZONE_CHANGED")
advance()
assert(not pending and scans.ZONE_CHANGED == 6 and profiles == 0)
print("Zone transitions, bounded retries and idle checks passed")
