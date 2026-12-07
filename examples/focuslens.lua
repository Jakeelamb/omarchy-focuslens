local home = os.getenv("HOME") or ""
local f = io.open(home .. "/.config/omarchy/shell.json", "r")
local json = f and f:read("a") or ""
if f then f:close() end
if not json:find('"io%.github%.jakeelamb%.focuslens"') then return end

local ok, focuslens = pcall(dofile, home .. "/.config/omarchy/plugins/io.github.jakeelamb.focuslens/hypr/focuslens.lua")
if not ok then return end

focuslens.setup({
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
})
