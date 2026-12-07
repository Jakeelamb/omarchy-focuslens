.pragma library

var MIN_WIDTH = 160
var MIN_HEIGHT = 40
var LINE_PADDING = 16
var PANE_INSET_X = 8
var MAX_PROFILES = 32
var MIN_DRAW_SPAN = 28

var DEFAULTS = {
  mode: "box",
  x: 240,
  y: 340,
  width: 960,
  height: 156,
  lineHeight: 28,
  dimOpacity: 0.64,
  feather: 32,
  cornerRadius: 16,
  blurEnabled: true,
  showGrip: true,
  followCursor: false,
  shortcutsEnabled: false,
  scrollMode: "glide",
  slowScrollEnabled: true,
  scrollSpeed: 0.30,
  initialized: false,
  profiles: {},
  previous: null
}

function clamp(value, low, high) {
  if (high < low) return low
  if (value < low) return low
  if (value > high) return high
  return value
}

function finiteNumber(value, fallback) {
  var parsed = Number(value)
  return isFinite(parsed) ? parsed : fallback
}

function normalizeAppKey(rawClass) {
  var text = String(rawClass || "").trim().toLowerCase()
  if (!text) return ""
  return text.replace(/[^a-z0-9._-]/g, "").slice(0, 64)
}

function normalizeLayout(raw, screenW, screenH) {
  if (!raw || typeof raw !== "object") return null
  var sw = Math.max(MIN_WIDTH, finiteNumber(screenW, 1920))
  var sh = Math.max(MIN_HEIGHT, finiteNumber(screenH, 1080))
  var mode = raw.mode === "band" ? "band" : "box"
  var w = Math.round(clamp(finiteNumber(raw.width, Math.round(sw * 0.56)), MIN_WIDTH, sw))
  var h = Math.round(clamp(finiteNumber(raw.height, heightForLines(5, DEFAULTS.lineHeight)), MIN_HEIGHT, sh))
  var x = Math.round(clamp(finiteNumber(raw.x, Math.round((sw - w) / 2)), 0, Math.max(0, sw - w)))
  var y = Math.round(clamp(finiteNumber(raw.y, Math.round((sh - h) / 2)), 0, Math.max(0, sh - h)))
  return { mode: mode, x: x, y: y, width: w, height: h }
}

function normalizeProfiles(rawProfiles, screenW, screenH) {
  var out = {}
  if (!rawProfiles || typeof rawProfiles !== "object") return out
  var keys = Object.keys(rawProfiles)
  var count = 0
  for (var i = 0; i < keys.length && count < MAX_PROFILES; i++) {
    var key = normalizeAppKey(keys[i])
    if (!key) continue
    var layout = normalizeLayout(rawProfiles[keys[i]], screenW, screenH)
    if (!layout) continue
    out[key] = layout
    count++
  }
  return out
}

function defaultState(screenW, screenH) {
  var sw = Math.max(MIN_WIDTH, finiteNumber(screenW, 1920))
  var sh = Math.max(MIN_HEIGHT, finiteNumber(screenH, 1080))
  var w = Math.round(clamp(sw * 0.56, MIN_WIDTH, sw - 64))
  var h = heightForLines(5, DEFAULTS.lineHeight)
  return {
    mode: DEFAULTS.mode,
    x: Math.round((sw - w) / 2),
    y: Math.round((sh - h) / 2),
    width: w,
    height: h,
    lineHeight: DEFAULTS.lineHeight,
    dimOpacity: DEFAULTS.dimOpacity,
    feather: DEFAULTS.feather,
    cornerRadius: DEFAULTS.cornerRadius,
    blurEnabled: DEFAULTS.blurEnabled,
    showGrip: DEFAULTS.showGrip,
    followCursor: DEFAULTS.followCursor,
    shortcutsEnabled: DEFAULTS.shortcutsEnabled,
    scrollMode: DEFAULTS.scrollMode,
    slowScrollEnabled: DEFAULTS.slowScrollEnabled,
    scrollSpeed: DEFAULTS.scrollSpeed,
    initialized: false,
    profiles: {},
    previous: null
  }
}

function normalizeState(raw, screenW, screenH) {
  var base = defaultState(screenW, screenH)
  var src = raw && typeof raw === "object" ? raw : {}
  var sw = Math.max(MIN_WIDTH, finiteNumber(screenW, 1920))
  var sh = Math.max(MIN_HEIGHT, finiteNumber(screenH, 1080))

  var mode = src.mode === "band" ? "band" : "box"
  var scrollMode = src.scrollMode === "slow" ? "slow" : "glide"
  var lineHeight = Math.round(clamp(finiteNumber(src.lineHeight, base.lineHeight), 16, 64))
  var width = Math.round(clamp(finiteNumber(src.width, base.width), MIN_WIDTH, sw))
  var height = Math.round(clamp(finiteNumber(src.height, base.height), MIN_HEIGHT, sh))
  var x = Math.round(clamp(finiteNumber(src.x, base.x), 0, Math.max(0, sw - width)))
  var y = Math.round(clamp(finiteNumber(src.y, base.y), 0, Math.max(0, sh - height)))
  var dimOpacity = Math.round(clamp(finiteNumber(src.dimOpacity, base.dimOpacity), 0.05, 0.92) * 100) / 100
  var feather = Math.round(clamp(finiteNumber(src.feather, base.feather), 0, 96))
  var cornerRadius = Math.round(clamp(finiteNumber(src.cornerRadius, base.cornerRadius), 0, 48))
  var scrollSpeed = Math.round(clamp(finiteNumber(src.scrollSpeed, base.scrollSpeed), 0.08, 1.0) * 100) / 100

  return {
    mode: mode,
    x: x,
    y: y,
    width: width,
    height: height,
    lineHeight: lineHeight,
    dimOpacity: dimOpacity,
    feather: feather,
    cornerRadius: cornerRadius,
    blurEnabled: typeof src.blurEnabled === "boolean" ? src.blurEnabled : base.blurEnabled,
    showGrip: typeof src.showGrip === "boolean" ? src.showGrip : base.showGrip,
    followCursor: typeof src.followCursor === "boolean" ? src.followCursor : base.followCursor,
    shortcutsEnabled: typeof src.shortcutsEnabled === "boolean" ? src.shortcutsEnabled : base.shortcutsEnabled,
    scrollMode: scrollMode,
    slowScrollEnabled: typeof src.slowScrollEnabled === "boolean" ? src.slowScrollEnabled : base.slowScrollEnabled,
    scrollSpeed: scrollSpeed,
    initialized: src.initialized === true,
    profiles: normalizeProfiles(src.profiles, sw, sh),
    previous: normalizeLayout(src.previous, sw, sh)
  }
}

function parseStateJson(text, screenW, screenH) {
  if (!text || typeof text !== "string" || text.length > 65536)
    return defaultState(screenW, screenH)
  try {
    return normalizeState(JSON.parse(text), screenW, screenH)
  } catch (e) {
    return defaultState(screenW, screenH)
  }
}

function layoutsEqual(a, b) {
  if (!a || !b) return false
  return a.mode === b.mode
    && Math.round(a.x) === Math.round(b.x)
    && Math.round(a.y) === Math.round(b.y)
    && Math.round(a.width) === Math.round(b.width)
    && Math.round(a.height) === Math.round(b.height)
}

function upsertProfile(profiles, appKey, layout, screenW, screenH) {
  var key = normalizeAppKey(appKey)
  var next = {}
  var src = profiles && typeof profiles === "object" ? profiles : {}
  var existingKeys = Object.keys(src)
  for (var i = 0; i < existingKeys.length; i++) {
    var k = normalizeAppKey(existingKeys[i])
    if (k && k !== key) next[k] = src[existingKeys[i]]
  }
  if (key) {
    var normalized = normalizeLayout(layout, screenW, screenH)
    if (normalized) next[key] = normalized
  }
  var allKeys = Object.keys(next)
  while (allKeys.length > MAX_PROFILES) {
    delete next[allKeys.shift()]
  }
  return next
}

function heightForLines(lines, lineHeight) {
  var count = clamp(Math.round(finiteNumber(lines, 5)), 1, 40)
  var lh = clamp(finiteNumber(lineHeight, DEFAULTS.lineHeight), 16, 64)
  return Math.round(count * lh + LINE_PADDING)
}

function linesForHeight(height, lineHeight) {
  var lh = clamp(finiteNumber(lineHeight, DEFAULTS.lineHeight), 16, 64)
  var h = Math.max(MIN_HEIGHT, finiteNumber(height, 156))
  return Math.max(1, Math.round((h - LINE_PADDING) / lh))
}

function clampRect(rect, screenW, screenH) {
  var sw = Math.max(MIN_WIDTH, finiteNumber(screenW, 1920))
  var sh = Math.max(MIN_HEIGHT, finiteNumber(screenH, 1080))
  var w = Math.round(clamp(finiteNumber(rect.width, MIN_WIDTH), MIN_WIDTH, sw))
  var h = Math.round(clamp(finiteNumber(rect.height, MIN_HEIGHT), MIN_HEIGHT, sh))
  var x = Math.round(clamp(finiteNumber(rect.x, 0), 0, Math.max(0, sw - w)))
  var y = Math.round(clamp(finiteNumber(rect.y, 0), 0, Math.max(0, sh - h)))
  return { x: x, y: y, width: w, height: h }
}

function resizeCenteredHeight(rect, nextHeight, screenW, screenH) {
  var sh = Math.max(MIN_HEIGHT, finiteNumber(screenH, 1080))
  var h = Math.round(clamp(finiteNumber(nextHeight, rect.height), MIN_HEIGHT, sh))
  var centerY = rect.y + rect.height / 2
  var y = Math.round(clamp(centerY - h / 2, 0, Math.max(0, sh - h)))
  return clampRect({ x: rect.x, y: y, width: rect.width, height: h }, screenW, screenH)
}

function nudgeRect(rect, dx, dy, isBand, screenW, screenH) {
  return clampRect({
    x: isBand ? rect.x : rect.x + finiteNumber(dx, 0),
    y: rect.y + finiteNumber(dy, 0),
    width: rect.width,
    height: rect.height
  }, screenW, screenH)
}

function resizeRectByDelta(rect, dw, dh, isBand, screenW, screenH) {
  var sw = Math.max(MIN_WIDTH, finiteNumber(screenW, 1920))
  var sh = Math.max(MIN_HEIGHT, finiteNumber(screenH, 1080))
  var nextW = isBand ? rect.width : clamp(rect.width + finiteNumber(dw, 0), MIN_WIDTH, sw)
  var nextH = clamp(rect.height + finiteNumber(dh, 0), MIN_HEIGHT, sh)
  var cx = rect.x + rect.width / 2
  var cy = rect.y + rect.height / 2
  return clampRect({
    x: isBand ? rect.x : cx - nextW / 2,
    y: cy - nextH / 2,
    width: nextW,
    height: nextH
  }, sw, sh)
}

function applyHandleDrag(startRect, handle, dx, dy, isBand, screenW, screenH) {
  var sw = Math.max(MIN_WIDTH, finiteNumber(screenW, 1920))
  var sh = Math.max(MIN_HEIGHT, finiteNumber(screenH, 1080))
  var left = startRect.x
  var top = startRect.y
  var right = startRect.x + startRect.width
  var bottom = startRect.y + startRect.height
  var deltaX = finiteNumber(dx, 0)
  var deltaY = finiteNumber(dy, 0)

  if (handle === "move") {
    return clampRect({
      x: isBand ? left : left + deltaX,
      y: top + deltaY,
      width: startRect.width,
      height: startRect.height
    }, sw, sh)
  }

  if (handle.indexOf("n") !== -1)
    top = clamp(top + deltaY, 0, bottom - MIN_HEIGHT)
  if (handle.indexOf("s") !== -1)
    bottom = clamp(bottom + deltaY, top + MIN_HEIGHT, sh)
  if (!isBand && handle.indexOf("w") !== -1)
    left = clamp(left + deltaX, 0, right - MIN_WIDTH)
  if (!isBand && handle.indexOf("e") !== -1)
    right = clamp(right + deltaX, left + MIN_WIDTH, sw)

  return clampRect({
    x: left,
    y: top,
    width: right - left,
    height: bottom - top
  }, sw, sh)
}

function snapToWindowRect(currentRect, activeWindow, monitorX, monitorY, screenW, screenH) {
  if (!activeWindow || !Array.isArray(activeWindow.at) || !Array.isArray(activeWindow.size))
    return null
  var winW = finiteNumber(activeWindow.size[0], 0)
  var winH = finiteNumber(activeWindow.size[1], 0)
  if (winW < MIN_WIDTH || winH < MIN_HEIGHT) return null

  var localX = finiteNumber(activeWindow.at[0], 0) - finiteNumber(monitorX, 0)
  var localY = finiteNumber(activeWindow.at[1], 0) - finiteNumber(monitorY, 0)
  var insetX = winW > MIN_WIDTH + PANE_INSET_X * 2 ? PANE_INSET_X : 0
  var width = Math.max(MIN_WIDTH, winW - insetX * 2)
  var height = clamp(finiteNumber(currentRect.height, heightForLines(5, DEFAULTS.lineHeight)), MIN_HEIGHT, winH)
  var x = localX + insetX
  var y = localY + (winH - height) / 2
  return clampRect({ x: x, y: y, width: width, height: height }, screenW, screenH)
}

function followCursorY(cursorGlobalY, monitorY, height, screenH) {
  var sh = Math.max(MIN_HEIGHT, finiteNumber(screenH, 1080))
  var h = clamp(finiteNumber(height, MIN_HEIGHT), MIN_HEIGHT, sh)
  var localY = finiteNumber(cursorGlobalY, sh / 2) - finiteNumber(monitorY, 0)
  return Math.round(clamp(localY - h / 2, 0, Math.max(0, sh - h)))
}

function gripGeometry(rect, isBand, screenW, screenH, gripW, gripH) {
  var sw = Math.max(MIN_WIDTH, finiteNumber(screenW, 1920))
  var sh = Math.max(MIN_HEIGHT, finiteNumber(screenH, 1080))
  var gw = Math.max(8, finiteNumber(gripW, 18))
  var gh = Math.max(24, finiteNumber(gripH, 48))
  var gap = 10
  var rightEdge = isBand ? sw - gw - 12 : rect.x + rect.width + gap
  var x = rightEdge + gw <= sw - 6 ? rightEdge : clamp(rect.x + rect.width - gw - gap, 6, sw - gw - 6)
  var y = Math.round(clamp(rect.y + (rect.height - gh) / 2, 8, Math.max(8, sh - gh - 8)))
  return { x: Math.round(x), y: y, width: gw, height: gh }
}

function edgeHandlesGeometry(rect, isBand, screenW, screenH, thickness, length, topWidth) {
  var sw = Math.max(MIN_WIDTH, finiteNumber(screenW, 1920))
  var sh = Math.max(MIN_HEIGHT, finiteNumber(screenH, 1080))
  var t = Math.max(14, finiteNumber(thickness, 22))
  var longSpan = Math.max(32, finiteNumber(length, 58))
  var topSpan = Math.max(longSpan, finiteNumber(topWidth, 92))
  var gap = 6
  var rx = isBand ? 0 : rect.x
  var rw = isBand ? sw : rect.width
  var ry = rect.y
  var rh = rect.height
  var tLen = Math.min(topSpan, Math.max(68, rw - 16))
  var hLen = Math.min(longSpan, Math.max(28, rw - 24))
  var vLen = Math.min(longSpan, Math.max(24, rh - 16))

  var topPreferredY = ry - t - gap
  var topY = topPreferredY >= 4 ? topPreferredY : clamp(ry + 4, 4, sh - t - 4)
  var bottomPreferredY = ry + rh + gap
  var bottomY = bottomPreferredY + t <= sh - 4 ? bottomPreferredY : clamp(ry + rh - t - 4, 4, sh - t - 4)
  var topX = Math.round(clamp(rx + (rw - tLen) / 2, 4, Math.max(4, sw - tLen - 4)))
  var bottomX = Math.round(clamp(rx + (rw - hLen) / 2, 4, Math.max(4, sw - hLen - 4)))

  var leftPreferredX = rx - t - gap
  var leftX = leftPreferredX >= 4 ? leftPreferredX : clamp(rx + 4, 4, sw - t - 4)
  var rightPreferredX = rx + rw + gap
  var rightX = rightPreferredX + t <= sw - 4 ? rightPreferredX : clamp(rx + rw - t - 4, 4, sw - t - 4)
  var vertY = Math.round(clamp(ry + (rh - vLen) / 2, 4, Math.max(4, sh - vLen - 4)))

  return {
    top: { x: topX, y: Math.round(topY), width: Math.round(tLen), height: Math.round(t) },
    bottom: { x: bottomX, y: Math.round(bottomY), width: Math.round(hLen), height: Math.round(t) },
    left: { x: Math.round(leftX), y: vertY, width: Math.round(t), height: Math.round(vLen) },
    right: { x: Math.round(rightX), y: vertY, width: Math.round(t), height: Math.round(vLen) }
  }
}

function isSubstantialDrag(x1, y1, x2, y2) {
  return Math.abs(finiteNumber(x2, 0) - finiteNumber(x1, 0)) >= MIN_DRAW_SPAN
    && Math.abs(finiteNumber(y2, 0) - finiteNumber(y1, 0)) >= MIN_DRAW_SPAN
}

function rectFromDragPoints(x1, y1, x2, y2, screenW, screenH) {
  var ax = finiteNumber(x1, 0)
  var ay = finiteNumber(y1, 0)
  var bx = finiteNumber(x2, ax)
  var by = finiteNumber(y2, ay)
  var left = Math.min(ax, bx)
  var top = Math.min(ay, by)
  var width = Math.max(MIN_WIDTH, Math.abs(bx - ax))
  var height = Math.max(MIN_HEIGHT, Math.abs(by - ay))
  return clampRect({ x: left, y: top, width: width, height: height }, screenW, screenH)
}

function hudPosition(rect, screenW, screenH, hudW, hudH) {
  var sw = Math.max(MIN_WIDTH, finiteNumber(screenW, 1920))
  var sh = Math.max(MIN_HEIGHT, finiteNumber(screenH, 1080))
  var hw = Math.max(100, finiteNumber(hudW, 420))
  var hh = Math.max(28, finiteNumber(hudH, 44))
  var margin = 16
  var centerX = rect.x + rect.width / 2
  var x = Math.round(clamp(centerX - hw / 2, margin, Math.max(margin, sw - hw - margin)))
  var belowY = rect.y + rect.height + margin
  var aboveY = rect.y - hh - margin
  var y = belowY + hh <= sh - margin
    ? belowY
    : (aboveY >= margin ? aboveY : Math.round(clamp(sh - hh - margin, margin, sh - hh)))
  return { x: x, y: Math.round(y) }
}

function sanitizeAddress(raw) {
  var text = String(raw || "").trim()
  return /^0x[0-9a-fA-F]{1,20}$/.test(text) ? text : ""
}

function scaleScrollFactor(base, speed) {
  var b = clamp(finiteNumber(base, 1.0), 0.02, 10.0)
  var s = clamp(finiteNumber(speed, DEFAULTS.scrollSpeed), 0.08, 1.0)
  return Math.round(clamp(b * s, 0.02, 10.0) * 1000) / 1000
}

function parseScrollBaseline(text) {
  if (!text || typeof text !== "string" || text.length > 65536) return null
  try {
    var parsed = JSON.parse(text)
    if (!parsed || typeof parsed !== "object") return null
    var mouse = clamp(finiteNumber(parsed.mouse, 1.0), 0.02, 10.0)
    var touchpad = clamp(finiteNumber(parsed.touchpad, 0.4), 0.02, 10.0)
    var windows = {}
    if (parsed.windows && typeof parsed.windows === "object") {
      var keys = Object.keys(parsed.windows)
      for (var i = 0; i < keys.length; i++) {
        var addr = sanitizeAddress(keys[i])
        if (!addr) continue
        var entry = parsed.windows[keys[i]]
        if (!entry || typeof entry !== "object") continue
        var wt = finiteNumber(entry.touchpad, NaN)
        var wm = finiteNumber(entry.mouse, NaN)
        var rec = {}
        if (isFinite(wt) && Math.abs(wt - touchpad) > 0.001)
          rec.touchpad = clamp(wt, 0.02, 10.0)
        if (isFinite(wm) && Math.abs(wm - mouse) > 0.001)
          rec.mouse = clamp(wm, 0.02, 10.0)
        if (rec.touchpad !== undefined || rec.mouse !== undefined)
          windows[addr] = rec
      }
    }
    return { mouse: mouse, touchpad: touchpad, windows: windows }
  } catch (e) {
    return null
  }
}

function buildScrollApplyLua(baseline, speed) {
  if (!baseline) return ""
  var s = clamp(finiteNumber(speed, DEFAULTS.scrollSpeed), 0.08, 1.0)
  var nextMouse = scaleScrollFactor(baseline.mouse, s)
  var nextTouchpad = scaleScrollFactor(baseline.touchpad, s)
  var parts = [
    "hl.config({ input = { scroll_factor = " + nextMouse + ", touchpad = { scroll_factor = " + nextTouchpad + " } } })"
  ]
  var windows = baseline.windows || {}
  var addrs = Object.keys(windows)
  for (var i = 0; i < addrs.length; i++) {
    var addr = sanitizeAddress(addrs[i])
    if (!addr) continue
    var rec = windows[addrs[i]]
    if (rec && rec.touchpad !== undefined) {
      parts.push('hl.dispatch(hl.dsp.window.set_prop({ prop = "scroll_touchpad", value = "' + scaleScrollFactor(rec.touchpad, s) + '", window = "address:' + addr + '" }))')
    }
    if (rec && rec.mouse !== undefined) {
      parts.push('hl.dispatch(hl.dsp.window.set_prop({ prop = "scroll_mouse", value = "' + scaleScrollFactor(rec.mouse, s) + '", window = "address:' + addr + '" }))')
    }
  }
  return parts.join("; ")
}

function buildScrollRestoreLua(baseline) {
  if (!baseline) return ""
  var baseMouse = clamp(finiteNumber(baseline.mouse, 1.0), 0.02, 10.0)
  var baseTouchpad = clamp(finiteNumber(baseline.touchpad, 0.4), 0.02, 10.0)
  var parts = [
    "hl.config({ input = { scroll_factor = " + baseMouse + ", touchpad = { scroll_factor = " + baseTouchpad + " } } })"
  ]
  var windows = baseline.windows || {}
  var addrs = Object.keys(windows)
  for (var i = 0; i < addrs.length; i++) {
    var addr = sanitizeAddress(addrs[i])
    if (!addr) continue
    var rec = windows[addrs[i]]
    if (rec && rec.touchpad !== undefined) {
      parts.push('hl.dispatch(hl.dsp.window.set_prop({ prop = "scroll_touchpad", value = "' + clamp(rec.touchpad, 0.02, 10.0) + '", window = "address:' + addr + '" }))')
    }
    if (rec && rec.mouse !== undefined) {
      parts.push('hl.dispatch(hl.dsp.window.set_prop({ prop = "scroll_mouse", value = "' + clamp(rec.mouse, 0.02, 10.0) + '", window = "address:' + addr + '" }))')
    }
  }
  return parts.join("; ")
}

var OPT_IN_SHORTCUTS = [
  { combo: "SUPER + R", modmask: 64, key: "r", cmd: "omarchy-shell -q focuslens toggle", desc: "Toggle FocusLens" },
  { combo: "SUPER + SHIFT + R", modmask: 65, key: "r", cmd: "omarchy-shell -q focuslens adjust", desc: "Adjust FocusLens window" },
  { combo: "SUPER + SHIFT + ALT + R", modmask: 73, key: "r", cmd: "omarchy-shell -q focuslens snap", desc: "Snap FocusLens to active pane" },
  { combo: "SUPER + SHIFT + mouse_up", modmask: 65, key: "mouse_up", cmd: "omarchy-shell -q focuslens scrollMove -48", desc: "Move FocusLens up" },
  { combo: "SUPER + SHIFT + mouse_down", modmask: 65, key: "mouse_down", cmd: "omarchy-shell -q focuslens scrollMove 48", desc: "Move FocusLens down" },
  { combo: "SUPER + CTRL + mouse_up", modmask: 68, key: "mouse_up", cmd: "omarchy-shell -q focuslens scrollResize 28", desc: "Grow FocusLens height" },
  { combo: "SUPER + CTRL + mouse_down", modmask: 68, key: "mouse_down", cmd: "omarchy-shell -q focuslens scrollResize -28", desc: "Shrink FocusLens height" }
]

var GLIDE_SHORTCUTS = [
  { combo: "mouse_down", modmask: 0, key: "mouse_down", cmd: "omarchy-shell -q focuslens glide 1", desc: "FocusLens glide down" },
  { combo: "mouse_up", modmask: 0, key: "mouse_up", cmd: "omarchy-shell -q focuslens glide -1", desc: "FocusLens glide up" }
]

function isBindingOccupied(existingBinds, modmask, key) {
  return findMatchingBindings(existingBinds, modmask, key).length > 0
}

function findMatchingBindings(existingBinds, modmask, key) {
  var matches = []
  if (!Array.isArray(existingBinds)) return matches
  var targetKey = String(key || "").toLowerCase()
  for (var i = 0; i < existingBinds.length; i++) {
    var b = existingBinds[i]
    if (!b || (b.submap && String(b.submap) !== "")) continue
    if (Number(b.modmask) === Number(modmask) && String(b.key || "").toLowerCase() === targetKey)
      matches.push(b)
  }
  return matches
}

function selectFreeBindings(candidates, existingBinds) {
  var free = []
  if (!Array.isArray(candidates) || !Array.isArray(existingBinds)) return free
  for (var i = 0; i < candidates.length; i++) {
    var c = candidates[i]
    if (!isBindingOccupied(existingBinds, c.modmask, c.key))
      free.push(c)
  }
  return free
}

function sanitizeCombo(raw) {
  var text = String(raw || "").trim()
  return /^[A-Za-z0-9_+ ]{1,64}$/.test(text) ? text : ""
}

function captureOwnedTokens(specs, afterBinds) {
  var owned = []
  if (!Array.isArray(specs) || !Array.isArray(afterBinds)) return owned
  for (var i = 0; i < specs.length; i++) {
    var spec = specs[i]
    var combo = sanitizeCombo(spec && spec.combo)
    if (!combo) continue
    var matches = findMatchingBindings(afterBinds, spec.modmask, spec.key)
    if (matches.length !== 1) continue
    var live = matches[0]
    if (String(live.description || "") !== String(spec.desc || "")) continue
    owned.push({
      combo: combo,
      modmask: Number(spec.modmask),
      key: String(spec.key || "").toLowerCase(),
      dispatcher: String(live.dispatcher || ""),
      arg: String(live.arg || ""),
      description: String(live.description || "")
    })
  }
  return owned
}

function filterStillOwnedTokens(ownedTokens, currentBinds) {
  var verified = []
  if (!Array.isArray(ownedTokens) || !Array.isArray(currentBinds)) return verified
  for (var i = 0; i < ownedTokens.length; i++) {
    var token = ownedTokens[i]
    var combo = sanitizeCombo(token && token.combo)
    if (!combo) continue
    var matches = findMatchingBindings(currentBinds, token.modmask, token.key)
    if (matches.length !== 1) continue
    var live = matches[0]
    if (String(live.dispatcher || "") === String(token.dispatcher || "")
      && String(live.arg || "") === String(token.arg || "")
      && String(live.description || "") === String(token.description || "")) {
      verified.push(token)
    }
  }
  return verified
}

function buildVerifiedUnbindCommand(ownedTokens, extraRestoreLua) {
  var tokens = []
  if (Array.isArray(ownedTokens)) {
    for (var i = 0; i < ownedTokens.length; i++) {
      var t = ownedTokens[i]
      var combo = sanitizeCombo(t && t.combo)
      if (!combo) continue
      tokens.push({
        combo: combo,
        modmask: Number(t.modmask),
        key: String(t.key || "").toLowerCase(),
        dispatcher: String(t.dispatcher || ""),
        arg: String(t.arg || ""),
        description: String(t.description || "")
      })
    }
  }
  var extra = String(extraRestoreLua || "").trim()
  if (tokens.length === 0 && !extra) return null
  var script = [
    'tokens="$1"',
    'extra="$2"',
    'lua_code=""',
    'if [[ -n $tokens && $tokens != "[]" ]]; then',
    '  binds=$(hyprctl binds -j 2>/dev/null || echo "[]")',
    '  lua_code=$(jq -nr --argjson owned "$tokens" --argjson live "${binds:-[]}" \'',
    '    [ $owned[] as $t',
    '      | [ $live[] | select(((.submap // "") == "") and (.modmask == $t.modmask) and ((.key // "" | ascii_downcase) == $t.key)) ] as $m',
    '      | select(($m | length) == 1',
    '        and (($m[0].dispatcher // "") == $t.dispatcher)',
    '        and (($m[0].arg // "" | tostring) == $t.arg)',
    '        and (($m[0].description // "") == $t.description))',
    '      | "hl.unbind(\\"" + $t.combo + "\\")"',
    '    ] | join("; ")',
    '  \' 2>/dev/null || true)',
    'fi',
    'if [[ -n $extra ]]; then',
    '  if [[ -n $lua_code ]]; then lua_code="$lua_code; $extra"; else lua_code="$extra"; fi',
    'fi',
    'if [[ -n $lua_code ]]; then hyprctl eval "$lua_code" >/dev/null 2>&1 || true; fi'
  ].join("\n")
  return ["bash", "-c", script, "focuslens-cleanup", JSON.stringify(tokens), extra]
}

function buildVerifiedBindCommand(specs, options) {
  var opts = options && typeof options === "object" ? options : {}
  var requireAll = opts.requireAll === true
  var scrollDelayMs = opts.scrollDelayMs !== undefined
    ? Math.round(clamp(finiteNumber(opts.scrollDelayMs, 18), 8, 100))
    : 0
  var cleanSpecs = []
  if (Array.isArray(specs)) {
    for (var i = 0; i < specs.length; i++) {
      var s = specs[i]
      var combo = sanitizeCombo(s && s.combo)
      if (!combo) continue
      cleanSpecs.push({
        combo: combo,
        modmask: Number(s.modmask),
        key: String(s.key || "").toLowerCase(),
        cmd: String(s.cmd || ""),
        desc: String(s.desc || "")
      })
    }
  }
  if (cleanSpecs.length === 0) return null
  var script = [
    'specs="$1"',
    'req_all="$2"',
    'new_delay="$3"',
    'before=$(hyprctl binds -j 2>/dev/null || echo "[]")',
    'free=$(jq -cn --argjson specs "$specs" --argjson live "${before:-[]}" \'',
    '  [ $specs[] as $s',
    '    | select(([ $live[] | select(((.submap // "") == "") and (.modmask == $s.modmask) and ((.key // "" | ascii_downcase) == $s.key)) ] | length) == 0)',
    '    | $s ]',
    '\' 2>/dev/null || echo "[]")',
    'want_n=$(jq -r "length" <<<"$specs")',
    'free_n=$(jq -r "length" <<<"$free")',
    'if [[ $free_n -eq 0 ]] || { [[ $req_all == "1" ]] && [[ $free_n -lt $want_n ]]; }; then',
    '  jq -cn --argjson occupied true \'{ok: false, occupied: $occupied, owned: []}\'',
    '  exit 0',
    'fi',
    'base_delay=""',
    'lua_code=$(jq -r \'[ .[] | "hl.bind(\\"" + .combo + "\\", hl.dsp.exec_cmd(\\"" + .cmd + "\\"), { description = \\"" + .desc + "\\" })" ] | join("; ")\' <<<"$free")',
    'if [[ $new_delay -gt 0 ]]; then',
    '  base_delay=$(hyprctl getoption binds:scroll_event_delay -j 2>/dev/null | jq -r ".int // 300")',
    '  lua_code="hl.config({ binds = { scroll_event_delay = $new_delay } }); $lua_code"',
    'fi',
    'if ! hyprctl eval "$lua_code" >/dev/null 2>&1; then',
    '  jq -cn \'{ok: false, occupied: false, owned: []}\'',
    '  exit 1',
    'fi',
    'after=$(hyprctl binds -j 2>/dev/null || echo "[]")',
    'jq -cn --argjson specs "$free" --argjson live "${after:-[]}" --arg bd "$base_delay" \'',
    '  {',
    '    ok: true,',
    '    occupied: false,',
    '    baseDelay: (if $bd == "" then null else ($bd | tonumber? // 300) end),',
    '    owned: [',
    '      $specs[] as $s',
    '      | [ $live[] | select(((.submap // "") == "") and (.modmask == $s.modmask) and ((.key // "" | ascii_downcase) == $s.key)) ] as $m',
    '      | select(($m | length) == 1 and (($m[0].description // "") == $s.desc))',
    '      | {',
    '          combo: $s.combo,',
    '          modmask: $s.modmask,',
    '          key: $s.key,',
    '          dispatcher: ($m[0].dispatcher // ""),',
    '          arg: ($m[0].arg // "" | tostring),',
    '          description: ($m[0].description // "")',
    '        }',
    '    ]',
    '  }',
    '\''
  ].join("\n")
  return ["bash", "-c", script, "focuslens-bind", JSON.stringify(cleanSpecs), requireAll ? "1" : "0", String(scrollDelayMs)]
}

function parseVerifiedBindResult(text) {
  if (!text || typeof text !== "string" || text.length > 65536) return null
  try {
    var parsed = JSON.parse(text)
    if (!parsed || typeof parsed !== "object") return null
    var owned = []
    if (Array.isArray(parsed.owned)) {
      for (var i = 0; i < parsed.owned.length; i++) {
        var t = parsed.owned[i]
        var combo = sanitizeCombo(t && t.combo)
        if (!combo) continue
        owned.push({
          combo: combo,
          modmask: Number(t.modmask),
          key: String(t.key || "").toLowerCase(),
          dispatcher: String(t.dispatcher || ""),
          arg: String(t.arg || ""),
          description: String(t.description || "")
        })
      }
    }
    var baseDelay = parsed.baseDelay === null || parsed.baseDelay === undefined
      ? null
      : Math.round(clamp(finiteNumber(parsed.baseDelay, 300), 10, 1000))
    return {
      ok: parsed.ok === true,
      occupied: parsed.occupied === true,
      baseDelay: baseDelay,
      owned: owned
    }
  } catch (e) {
    return null
  }
}

function glideStepPx(speed, lineHeight) {
  var s = clamp(finiteNumber(speed, DEFAULTS.scrollSpeed), 0.08, 1.0)
  var lh = clamp(finiteNumber(lineHeight, DEFAULTS.lineHeight), 16, 64)
  return Math.max(6, Math.round(lh * (0.25 + s * 1.65)))
}

function buildLayerRulesLua(blurEnabled) {
  var blurVal = blurEnabled ? "true" : "false"
  return [
    'hl.layer_rule({ match = { namespace = "^omarchy-focuslens-blur$" }, blur = ' + blurVal + ', ignore_alpha = 0.04, no_anim = true, animation = "none" })',
    'hl.layer_rule({ match = { namespace = "^omarchy-focuslens-plain$" }, blur = false, no_anim = true, animation = "none" })'
  ].join("; ")
}

function buildScrollDelayRestoreLua(baseDelayMs) {
  if (baseDelayMs === null || baseDelayMs === undefined || !isFinite(Number(baseDelayMs))) return ""
  var delay = Math.round(clamp(finiteNumber(baseDelayMs, 300), 10, 1000))
  return "hl.config({ binds = { scroll_event_delay = " + delay + " } })"
}

function parseBlurBaseline(text) {
  if (!text || typeof text !== "string" || text.length > 8192) return null
  try {
    var parsed = JSON.parse(text)
    if (!parsed || typeof parsed !== "object") return null
    return {
      enabled: parsed.enabled === true,
      proportional: parsed.proportional === true,
      hasProportional: parsed.hasProportional === true
    }
  } catch (e) {
    return null
  }
}

function buildBlurEnableLua(baseline) {
  if (!baseline) return ""
  var parts = []
  if (!baseline.enabled) parts.push("enabled = true")
  if (baseline.hasProportional && !baseline.proportional) parts.push("proportional = true")
  if (parts.length === 0) return ""
  return "hl.config({ decoration = { blur = { " + parts.join(", ") + " } } })"
}

function buildBlurRestoreLua(baseline) {
  if (!baseline) return ""
  var parts = []
  if (!baseline.enabled) parts.push("enabled = false")
  if (baseline.hasProportional && !baseline.proportional) parts.push("proportional = false")
  if (parts.length === 0) return ""
  return "hl.config({ decoration = { blur = { " + parts.join(", ") + " } } })"
}

function buildPageTurnLua(direction) {
  var key = direction > 0 ? "Page_Down" : "Page_Up"
  return 'hl.dispatch(hl.dsp.send_key_state({ mods = "", key = "' + key + '", state = "down" })); '
    + 'hl.timer(function() hl.dispatch(hl.dsp.send_key_state({ mods = "", key = "' + key + '", state = "up" })) end, { timeout = 40, type = "oneshot" })'
}

function dampStep(current, target, dtSeconds, lambda) {
  var dt = clamp(finiteNumber(dtSeconds, 0.016), 0.001, 0.05)
  var rate = clamp(finiteNumber(lambda, 16), 1, 60)
  var diff = target - current
  if (Math.abs(diff) <= 0.15) return target
  return current + diff * (1 - Math.exp(-dt * rate))
}
