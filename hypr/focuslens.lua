local M = {}

M.VERSION = "1.0.0"

M.DEFAULTS = {
  enabled = true,
  blur = true,
  blur_size = 5,
  blur_passes = 2,
  proportional_blur = true,
  ignore_alpha = 0.04,
  scroll_step = 48,
  resize_step = 28,
  toggle_key = "SUPER + R",
  adjust_key = "SUPER + SHIFT + R",
  snap_key = "SUPER + SHIFT + ALT + R",
  scroll_up_key = "SUPER + SHIFT + mouse_up",
  scroll_down_key = "SUPER + SHIFT + mouse_down",
  resize_up_key = "SUPER + CTRL + mouse_up",
  resize_down_key = "SUPER + CTRL + mouse_down",
}

local HOME = os.getenv("HOME") or ""
local SHELL_JSON = HOME .. "/.config/omarchy/shell.json"

local function read(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local content = f:read("a")
  f:close()
  return content
end

function M.resolve(user)
  local s, problems = {}, {}
  for k, v in pairs(M.DEFAULTS) do s[k] = v end

  for k, v in pairs(user or {}) do
    if M.DEFAULTS[k] == nil then
      problems[#problems + 1] = string.format("unknown setting '%s'", tostring(k))
    else
      s[k] = v
    end
  end

  for _, k in ipairs({ "enabled", "blur", "proportional_blur" }) do
    if type(s[k]) ~= "boolean" then
      problems[#problems + 1] = string.format("'%s' must be true or false", k)
      s[k] = M.DEFAULTS[k]
    end
  end

  if type(s.blur_size) ~= "number" or s.blur_size < 1 or s.blur_size > 24 then
    problems[#problems + 1] = "'blur_size' must be a number from 1 to 24"
    s.blur_size = type(s.blur_size) == "number" and math.max(1, math.min(24, math.floor(s.blur_size))) or M.DEFAULTS.blur_size
  end

  if type(s.blur_passes) ~= "number" or s.blur_passes < 1 or s.blur_passes > 6 then
    problems[#problems + 1] = "'blur_passes' must be a number from 1 to 6"
    s.blur_passes = type(s.blur_passes) == "number" and math.max(1, math.min(6, math.floor(s.blur_passes))) or M.DEFAULTS.blur_passes
  end

  if type(s.ignore_alpha) ~= "number" or s.ignore_alpha < 0 or s.ignore_alpha > 0.5 then
    problems[#problems + 1] = "'ignore_alpha' must be a number from 0 to 0.5"
    s.ignore_alpha = type(s.ignore_alpha) == "number" and math.max(0, math.min(0.5, s.ignore_alpha)) or M.DEFAULTS.ignore_alpha
  end

  for _, spec in ipairs({ { "scroll_step", 4, 240 }, { "resize_step", 4, 200 } }) do
    local k, lo, hi = spec[1], spec[2], spec[3]
    if type(s[k]) ~= "number" or s[k] < lo or s[k] > hi then
      problems[#problems + 1] = string.format("'%s' must be a number from %d to %d", k, lo, hi)
      s[k] = type(s[k]) == "number" and math.max(lo, math.min(hi, math.floor(s[k]))) or M.DEFAULTS[k]
    end
  end

  for _, k in ipairs({
    "toggle_key",
    "adjust_key",
    "snap_key",
    "scroll_up_key",
    "scroll_down_key",
    "resize_up_key",
    "resize_down_key",
  }) do
    if s[k] ~= false and type(s[k]) ~= "string" then
      problems[#problems + 1] = string.format("'%s' must be a keybinding string or false", k)
      s[k] = M.DEFAULTS[k]
    end
  end

  return s, problems
end

function M.enabled_in_omarchy(shell_json_path)
  local json = read(shell_json_path or SHELL_JSON)
  if not json then return false end
  return json:find('"io%.github%.jakeelamb%.focuslens"') ~= nil
end

function M.setup(user)
  if not M.enabled_in_omarchy() then
    return nil
  end

  _G._focuslens_user_configured = true
  local s = M.resolve(user)
  if not s.enabled then
    return s
  end

  if hl and hl.layer_rule then
    hl.layer_rule({
      match = { namespace = "^omarchy-focuslens-blur$" },
      blur = s.blur,
      ignore_alpha = s.ignore_alpha,
      no_anim = true,
      animation = "none",
    })
    hl.layer_rule({
      match = { namespace = "^omarchy-focuslens-plain$" },
      blur = false,
      no_anim = true,
      animation = "none",
    })
  end

  if s.blur and hl and hl.config then
    local blur_cfg = {
      enabled = true,
      size = s.blur_size,
      passes = s.blur_passes,
      new_optimizations = true,
      xray = false,
      noise = 0.01,
      brightness = 0.85,
      contrast = 1.0,
      vibrancy = 0.16,
      vibrancy_darkness = 0.25,
    }
    if not hl.get_config or hl.get_config("decoration.blur.proportional") ~= nil then
      blur_cfg.proportional = s.proportional_blur
    end
    hl.config({ decoration = { blur = blur_cfg } })
  end

  if o and o.bind then
    if s.toggle_key then
      o.bind(s.toggle_key, "Toggle FocusLens", "omarchy-shell -q focuslens toggle")
    end
    if s.adjust_key then
      o.bind(s.adjust_key, "Adjust FocusLens window", "omarchy-shell -q focuslens adjust")
    end
    if s.snap_key then
      o.bind(s.snap_key, "Snap FocusLens to active pane", "omarchy-shell -q focuslens snap")
    end
    if s.scroll_up_key then
      o.bind(s.scroll_up_key, "Move FocusLens up", "omarchy-shell -q focuslens scrollMove -" .. tostring(s.scroll_step))
    end
    if s.scroll_down_key then
      o.bind(s.scroll_down_key, "Move FocusLens down", "omarchy-shell -q focuslens scrollMove " .. tostring(s.scroll_step))
    end
    if s.resize_up_key then
      o.bind(s.resize_up_key, "Grow FocusLens height", "omarchy-shell -q focuslens scrollResize " .. tostring(s.resize_step))
    end
    if s.resize_down_key then
      o.bind(s.resize_down_key, "Shrink FocusLens height", "omarchy-shell -q focuslens scrollResize -" .. tostring(s.resize_step))
    end
  end

  return s
end

return M
