local script_dir = debug.getinfo(1, "S").source:match("^@(.*)/[^/]+$") or "."
local root_dir = script_dir .. "/.."
local mod = dofile(root_dir .. "/hypr/focuslens.lua")

local function eq(a, b, msg)
  if a ~= b then
    error(string.format("%s: expected %s, got %s", msg or "assert", tostring(b), tostring(a)), 2)
  end
end

local s, problems = mod.resolve({})
eq(#problems, 0, "default problems")
eq(s.enabled, true, "default enabled")
eq(s.blur, true, "default blur")
eq(s.blur_size, 5, "default blur_size")
eq(s.blur_passes, 2, "default blur_passes")
eq(s.proportional_blur, true, "default proportional_blur")
eq(s.toggle_key, "SUPER + R", "default toggle_key")

local s2, p2 = mod.resolve({
  blur_size = 99,
  blur_passes = 0,
  ignore_alpha = 2.0,
  unknown_opt = 1,
  toggle_key = 123,
  blur = "yes",
})
eq(#p2, 6, "problem count")
eq(s2.blur_size, 24, "clamped blur_size")
eq(s2.blur_passes, 1, "clamped blur_passes")
eq(s2.ignore_alpha, 0.5, "clamped ignore_alpha")
eq(s2.toggle_key, "SUPER + R", "fallback toggle_key")
eq(s2.blur, true, "fallback blur")

local tmp_enabled = os.tmpname()
local f = assert(io.open(tmp_enabled, "w"))
f:write('{"plugins":[{"id":"io.github.jakeelamb.focuslens"}]}\n')
f:close()
eq(mod.enabled_in_omarchy(tmp_enabled), true, "enabled detection")
os.remove(tmp_enabled)

local tmp_disabled = os.tmpname()
local f2 = assert(io.open(tmp_disabled, "w"))
f2:write('{"plugins":[{"id":"other.plugin"}]}\n')
f2:close()
eq(mod.enabled_in_omarchy(tmp_disabled), false, "disabled detection")
os.remove(tmp_disabled)

local orig_enabled = mod.enabled_in_omarchy
mod.enabled_in_omarchy = function() return true end

local recorded_rules = {}
local recorded_cfg = nil
local recorded_binds = {}

_G.hl = {
  layer_rule = function(rule) recorded_rules[#recorded_rules + 1] = rule end,
  config = function(cfg) recorded_cfg = cfg end,
  get_config = function(key)
    if key == "decoration.blur.proportional" then return false end
    return nil
  end,
}
_G.o = {
  bind = function(key, desc, cmd) recorded_binds[#recorded_binds + 1] = { key = key, desc = desc, cmd = cmd } end,
}

mod.setup({ blur_size = 6, adjust_key = false, scroll_step = 60, resize_step = 30 })
eq(#recorded_rules, 2, "layer rule count")
eq(recorded_rules[1].match.namespace, "^omarchy-focuslens-blur$", "blur namespace")
eq(recorded_rules[1].blur, true, "blur rule enabled")
eq(recorded_rules[2].match.namespace, "^omarchy-focuslens-plain$", "plain namespace")
eq(recorded_rules[2].blur, false, "plain rule disabled")
eq(recorded_cfg.decoration.blur.size, 6, "blur size applied")
eq(recorded_cfg.decoration.blur.proportional, true, "proportional blur applied")
eq(#recorded_binds, 6, "adjust_key=false omits adjust bind while keeping scroll binds")
eq(recorded_binds[1].cmd, "omarchy-shell -q focuslens toggle", "toggle bind cmd")
eq(recorded_binds[2].cmd, "omarchy-shell -q focuslens snap", "snap bind cmd")
eq(recorded_binds[3].cmd, "omarchy-shell -q focuslens scrollMove -60", "scroll up cmd")
eq(recorded_binds[4].cmd, "omarchy-shell -q focuslens scrollMove 60", "scroll down cmd")
eq(recorded_binds[5].cmd, "omarchy-shell -q focuslens scrollResize 30", "resize up cmd")
eq(recorded_binds[6].cmd, "omarchy-shell -q focuslens scrollResize -30", "resize down cmd")

mod.enabled_in_omarchy = function() return false end
recorded_rules = {}
local disabled_ret = mod.setup({})
eq(disabled_ret, nil, "setup returns nil when disabled")
eq(#recorded_rules, 0, "no rules registered when disabled")

mod.enabled_in_omarchy = orig_enabled

print("test_hypr.lua: all assertions passed")
