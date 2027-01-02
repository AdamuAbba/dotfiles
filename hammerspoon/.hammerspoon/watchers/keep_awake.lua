--- === KeepAwake ===
---
--- While switched on, keeps the Mac from sleeping as long as the Rex app is
--- running, on battery and with the lid closed too. The display still turns off.
--- Below MIN_BATTERY percent without a charger, sleep is allowed again.
---
local utils = require("helpers.utils")

local obj = {}
obj.__index = obj

obj.name = "KeepAwake"

local REX = "com.superlogical.rex"
local SETTING = "keepAwake"
local MIN_BATTERY = 15

local function battery_ok()
  return hs.battery.powerSource() ~= "Battery Power" or (hs.battery.percentage() or 100) >= MIN_BATTERY
end

function obj.is_on()
  return hs.settings.get(SETTING) == true
end

-- Only this pmset setting stops sleep with the lid closed. It needs root, which
-- /etc/sudoers.d/keep-awake allows for these two commands (see the README).
local function sync()
  local rex_running = #hs.application.applicationsForBundleID(REX) > 0
  local wanted = obj.is_on() and rex_running and battery_ok()
  local active = hs.execute("/usr/bin/pmset -g"):match("SleepDisabled%s+1") ~= nil
  if wanted == active then
    return true
  end

  local _, ok = hs.execute("/usr/bin/sudo -n /usr/bin/pmset -a disablesleep " .. (wanted and 1 or 0))
  if not ok then
    utils:nerd_alert("Keep awake failed: sudo rule missing?")
  end
  return ok
end

function obj:toggle()
  local on = not obj.is_on()
  hs.settings.set(SETTING, on)
  if sync() then
    utils:nerd_alert(on and "󰅶 Keep awake on, while Rex runs" or "󰒲 Keep awake off")
  end
end

function obj:start()
  sync()
  self.watcher = hs.application.watcher
    .new(function(_, event)
      if event == hs.application.watcher.launched or event == hs.application.watcher.terminated then
        -- a moment later, so an app that quit is gone from the list
        hs.timer.doAfter(1, sync)
      end
    end)
    :start()
  self.battery_watcher = hs.battery.watcher.new(sync):start()
  return self
end

return obj
