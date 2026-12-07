import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import "FocusLensModel.js" as Model

Item {
  id: root

  property var shell: null

  property bool active: false
  property bool adjusting: false
  property string mode: "box"
  property real apertureX: 240
  property real apertureY: 340
  property real apertureWidth: 960
  property real apertureHeight: 156
  property int lineHeight: 28
  property real dimOpacity: 0.64
  property int feather: 32
  property int cornerRadius: 16
  property bool blurEnabled: true
  property bool showGrip: true
  property bool followCursor: false
  property bool shortcutsEnabled: false
  property string scrollMode: "glide"
  property bool slowScrollEnabled: true
  property real scrollSpeed: 0.30
  property bool initialized: false
  property var profiles: ({})
  property var previousLayout: null
  property string activeAppKey: ""

  property var scrollBaseline: null
  property var blurBaseline: null
  property var ownedShortcutTokens: []
  property var ownedGlideTokens: []
  property var baseScrollEventDelay: null

  property var hyprOpQueue: []
  property var currentHyprOp: null
  property string hyprOpOutput: ""
  property bool hyprOpExited: false
  property bool hyprOpStreamDone: false
  property int hyprOpExitCode: 0
  property int hyprOpGeneration: 0
  property bool shortcutBindInFlight: false
  property bool glideBindInFlight: false
  property bool scrollCaptureInFlight: false
  property bool blurCaptureInFlight: false

  property real paneTop: 0
  property real paneBottom: 1080
  property int edgePushDir: 0
  property int edgePushCount: 0
  property double lastPageTurnMs: 0

  property real screenWidth: 1920
  property real screenHeight: 1080
  property real monitorX: 0
  property real monitorY: 0
  property bool stateLoaded: false

  readonly property int approxLines: Model.linesForHeight(apertureHeight, lineHeight)
  readonly property bool hasPrevious: !!previousLayout
  readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/focuslens"
  readonly property string statePath: stateDir + "/state.json"

  function currentRect() {
    return {
      x: apertureX,
      y: apertureY,
      width: apertureWidth,
      height: apertureHeight
    }
  }

  function currentLayout() {
    return {
      mode: mode,
      x: Math.round(apertureX),
      y: Math.round(apertureY),
      width: Math.round(apertureWidth),
      height: Math.round(apertureHeight)
    }
  }

  function applyStateObject(parsed) {
    mode = parsed.mode
    apertureX = parsed.x
    apertureY = parsed.y
    apertureWidth = parsed.width
    apertureHeight = parsed.height
    lineHeight = parsed.lineHeight
    dimOpacity = parsed.dimOpacity
    feather = parsed.feather
    cornerRadius = parsed.cornerRadius
    blurEnabled = parsed.blurEnabled
    showGrip = parsed.showGrip
    followCursor = parsed.followCursor
    shortcutsEnabled = parsed.shortcutsEnabled
    scrollMode = parsed.scrollMode
    slowScrollEnabled = parsed.slowScrollEnabled
    scrollSpeed = parsed.scrollSpeed
    initialized = parsed.initialized
    profiles = parsed.profiles || ({})
    previousLayout = parsed.previous || null
  }

  function serializedState() {
    return JSON.stringify({
      mode: mode,
      x: Math.round(apertureX),
      y: Math.round(apertureY),
      width: Math.round(apertureWidth),
      height: Math.round(apertureHeight),
      lineHeight: lineHeight,
      dimOpacity: Math.round(dimOpacity * 100) / 100,
      feather: feather,
      cornerRadius: cornerRadius,
      blurEnabled: blurEnabled,
      showGrip: showGrip,
      followCursor: followCursor,
      shortcutsEnabled: shortcutsEnabled,
      scrollMode: scrollMode,
      slowScrollEnabled: slowScrollEnabled,
      scrollSpeed: Math.round(scrollSpeed * 100) / 100,
      initialized: initialized,
      profiles: profiles,
      previous: previousLayout
    }, null, 2) + "\n"
  }

  function scheduleSave() {
    if (!stateLoaded) return
    saveTimer.restart()
  }

  function flushSave() {
    mkdirProcess.running = true
  }

  function rememberPrevious() {
    var snap = currentLayout()
    if (!Model.layoutsEqual(previousLayout, snap)) {
      previousLayout = snap
    }
  }

  function commitLayoutChange() {
    if (activeAppKey) {
      profiles = Model.upsertProfile(profiles, activeAppKey, currentLayout(), screenWidth, screenHeight)
    }
    scheduleSave()
  }

  function restorePrevious() {
    if (!previousLayout) return false
    var target = Model.normalizeLayout(previousLayout, screenWidth, screenHeight)
    if (!target) return false
    var before = currentLayout()
    mode = target.mode
    apertureX = target.x
    apertureY = target.y
    apertureWidth = target.width
    apertureHeight = target.height
    previousLayout = before
    initialized = true
    commitLayoutChange()
    return true
  }

  function applyRect(rect, persist) {
    var clamped = Model.clampRect(rect, screenWidth, screenHeight)
    apertureX = clamped.x
    apertureY = clamped.y
    apertureWidth = clamped.width
    apertureHeight = clamped.height
    initialized = true
    if (persist !== false) commitLayoutChange()
  }

  function updateScreenBounds(w, h, mx, my) {
    if (w > 1) screenWidth = w
    if (h > 1) screenHeight = h
    monitorX = mx
    monitorY = my
    var clamped = Model.clampRect(currentRect(), screenWidth, screenHeight)
    apertureX = clamped.x
    apertureY = clamped.y
    apertureWidth = clamped.width
    apertureHeight = clamped.height
  }

  function enqueueHyprOp(command, onComplete) {
    if (!command || command.length === 0) return
    var nextQueue = hyprOpQueue.slice()
    nextQueue.push({
      command: command,
      onComplete: onComplete || null,
      generation: hyprOpGeneration
    })
    hyprOpQueue = nextQueue
    drainHyprQueue()
  }

  function drainHyprQueue() {
    if (hyprOpProcess.running || currentHyprOp !== null || hyprOpQueue.length === 0) return
    var nextQueue = hyprOpQueue.slice()
    var op = nextQueue.shift()
    hyprOpQueue = nextQueue
    currentHyprOp = op
    hyprOpOutput = ""
    hyprOpExited = false
    hyprOpStreamDone = false
    hyprOpExitCode = 0
    hyprOpProcess.command = op.command
    hyprOpProcess.running = true
  }

  function finishCurrentHyprOp() {
    if (!hyprOpExited || !hyprOpStreamDone || currentHyprOp === null) return
    var op = currentHyprOp
    var out = hyprOpOutput
    var code = hyprOpExitCode
    currentHyprOp = null
    hyprOpOutput = ""
    hyprOpExited = false
    hyprOpStreamDone = false
    if (op && typeof op.onComplete === "function") {
      op.onComplete(code, out, op.generation !== root.hyprOpGeneration)
    }
    drainHyprQueue()
  }

  function enqueueHyprEval(luaCode) {
    if (!luaCode) return
    enqueueHyprOp(["hyprctl", "eval", luaCode], null)
  }

  function applyLayerRules() {
    enqueueHyprEval(Model.buildLayerRulesLua(blurEnabled))
  }

  function setActive(next) {
    var want = !!next
    if (want === active) return
    active = want
    if (!active) {
      adjusting = false
      syncSlowScroll()
      syncBlurSettings()
      return
    }
    syncBlurSettings()
    syncSlowScroll()
    if (!activateProcess.running) activateProcess.running = true
  }

  function toggleActive() {
    setActive(!active)
  }

  function setAdjusting(next) {
    var want = !!next
    if (want && !active) setActive(true)
    adjusting = want
  }

  function toggleAdjusting() {
    setAdjusting(!adjusting)
  }

  function setMode(nextMode) {
    var target = nextMode === "toggle" ? (mode === "band" ? "box" : "band") : (nextMode === "band" ? "band" : "box")
    if (mode === target) return
    rememberPrevious()
    mode = target
    commitLayoutChange()
  }

  function setDimOpacity(value) {
    dimOpacity = Math.round(Model.clamp(Model.finiteNumber(value, dimOpacity), 0.05, 0.92) * 100) / 100
    scheduleSave()
  }

  function setFeather(value) {
    feather = Math.round(Model.clamp(Model.finiteNumber(value, feather), 0, 96))
    scheduleSave()
  }

  function setCornerRadius(value) {
    cornerRadius = Math.round(Model.clamp(Model.finiteNumber(value, cornerRadius), 0, 48))
    scheduleSave()
  }

  function setBlurEnabled(value) {
    var want = !!value
    if (blurEnabled === want) return
    blurEnabled = want
    applyLayerRules()
    syncBlurSettings()
    scheduleSave()
  }

  function setShowGrip(value) {
    var want = !!value
    if (showGrip === want) return
    showGrip = want
    scheduleSave()
  }

  function setFollowCursor(value) {
    var want = !!value
    if (followCursor === want) return
    followCursor = want
    scheduleSave()
  }

  function setShortcutsEnabled(value) {
    var want = !!value
    if (shortcutsEnabled === want) return
    shortcutsEnabled = want
    syncOptInShortcuts()
    scheduleSave()
  }

  function setSlowScrollEnabled(value) {
    var want = !!value
    if (slowScrollEnabled === want) return
    slowScrollEnabled = want
    syncSlowScroll()
    scheduleSave()
  }

  function setScrollMode(nextMode) {
    var target = nextMode === "toggle"
      ? (scrollMode === "glide" ? "slow" : "glide")
      : (nextMode === "slow" ? "slow" : "glide")
    if (scrollMode === target) return
    scrollMode = target
    syncSlowScroll()
    scheduleSave()
  }

  function setScrollSpeed(value) {
    var next = Math.round(Model.clamp(Model.finiteNumber(value, scrollSpeed), 0.08, 1.0) * 100) / 100
    if (next === scrollSpeed) return
    scrollSpeed = next
    if (active && slowScrollEnabled && scrollMode === "slow") syncSlowScroll()
    scheduleSave()
  }

  function syncOptInShortcuts() {
    if (shortcutsEnabled) {
      if (ownedShortcutTokens.length > 0 || shortcutBindInFlight) return
      var bindCmd = Model.buildVerifiedBindCommand(Model.OPT_IN_SHORTCUTS, { requireAll: false })
      if (!bindCmd) return
      shortcutBindInFlight = true
      enqueueHyprOp(bindCmd, function(exitCode, stdout, stale) {
        root.shortcutBindInFlight = false
        if (stale || exitCode !== 0) return
        var res = Model.parseVerifiedBindResult(stdout)
        if (!res || !res.ok || res.owned.length === 0) return
        if (root.shortcutsEnabled) {
          root.ownedShortcutTokens = res.owned
        } else {
          var undoCmd = Model.buildVerifiedUnbindCommand(res.owned, "")
          if (undoCmd) root.enqueueHyprOp(undoCmd, null)
        }
      })
      return
    }
    if (ownedShortcutTokens.length > 0) {
      var tokens = ownedShortcutTokens.slice()
      ownedShortcutTokens = []
      var unbindCmd = Model.buildVerifiedUnbindCommand(tokens, "")
      if (unbindCmd) enqueueHyprOp(unbindCmd, null)
    }
  }

  function syncBlurSettings() {
    if (active && blurEnabled) {
      if (blurBaseline) {
        enqueueHyprEval(Model.buildBlurEnableLua(blurBaseline))
      } else if (!blurCaptureInFlight) {
        blurCaptureInFlight = true
        enqueueHyprOp([
          "bash",
          "-c",
          "en=$(hyprctl getoption decoration:blur:enabled -j 2>/dev/null | jq -r '.bool // false'); "
            + "pr_raw=$(hyprctl getoption decoration:blur:proportional -j 2>/dev/null || true); "
            + "has_pr=$(jq -r 'if has(\"bool\") then true else false end' <<<\"$pr_raw\" 2>/dev/null || echo false); "
            + "pr=$(jq -r '.bool // false' <<<\"$pr_raw\" 2>/dev/null || echo false); "
            + "jq -cn --argjson en \"${en:-false}\" --argjson pr \"${pr:-false}\" --argjson hp \"${has_pr:-false}\" "
            + "'{enabled: $en, proportional: $pr, hasProportional: $hp}'"
        ], function(exitCode, stdout, stale) {
          root.blurCaptureInFlight = false
          if (stale || exitCode !== 0) return
          var parsed = Model.parseBlurBaseline(stdout)
          if (!parsed || !root.active || !root.blurEnabled) return
          root.blurBaseline = parsed
          root.enqueueHyprEval(Model.buildBlurEnableLua(parsed))
        })
      }
      return
    }
    if (blurBaseline) {
      var restoreCode = Model.buildBlurRestoreLua(blurBaseline)
      blurBaseline = null
      enqueueHyprEval(restoreCode)
    }
  }

  function releaseGlideBindings() {
    if (ownedGlideTokens.length === 0 && baseScrollEventDelay === null) return
    var tokens = ownedGlideTokens.slice()
    var delay = baseScrollEventDelay
    ownedGlideTokens = []
    baseScrollEventDelay = null
    var disableCmd = Model.buildVerifiedUnbindCommand(tokens, Model.buildScrollDelayRestoreLua(delay))
    if (disableCmd) enqueueHyprOp(disableCmd, null)
  }

  function releaseSlowScrollBaseline() {
    if (!scrollBaseline) return
    var restoreCode = Model.buildScrollRestoreLua(scrollBaseline)
    scrollBaseline = null
    enqueueHyprEval(restoreCode)
  }

  function enqueueSlowScrollCapture() {
    if (scrollCaptureInFlight) return
    scrollCaptureInFlight = true
    enqueueHyprOp([
      "bash",
      "-c",
      "m=$(hyprctl getoption input:scroll_factor -j 2>/dev/null | jq -r '.float // 1'); "
        + "t=$(hyprctl getoption input:touchpad:scroll_factor -j 2>/dev/null | jq -r '.float // 0.4'); "
        + "wins='{}'; "
        + "while IFS= read -r addr; do "
        + "  [[ -n $addr ]] || continue; "
        + "  wt=$(hyprctl getprop \"address:$addr\" scroll_touchpad 2>/dev/null | tr -d '[:space:]'); "
        + "  wm=$(hyprctl getprop \"address:$addr\" scroll_mouse 2>/dev/null | tr -d '[:space:]'); "
        + "  wins=$(jq -cn --argjson w \"$wins\" --arg a \"$addr\" --arg wt \"$wt\" --arg wm \"$wm\" "
        + "    '$w + {($a): {touchpad: ($wt | tonumber? // null), mouse: ($wm | tonumber? // null)}}'); "
        + "done < <(hyprctl clients -j 2>/dev/null | jq -r '.[].address // empty'); "
        + "jq -cn --arg m \"$m\" --arg t \"$t\" --argjson w \"$wins\" "
        + "  '{mouse: ($m | tonumber? // 1), touchpad: ($t | tonumber? // 0.4), windows: $w}'"
    ], function(exitCode, stdout, stale) {
      root.scrollCaptureInFlight = false
      if (stale || exitCode !== 0) return
      var parsed = Model.parseScrollBaseline(stdout)
      if (!parsed) return
      if (root.active && root.slowScrollEnabled && (root.scrollMode === "slow" || root.ownedGlideTokens.length === 0)) {
        root.scrollBaseline = parsed
        root.enqueueHyprEval(Model.buildScrollApplyLua(parsed, root.scrollSpeed))
      }
    })
  }

  function syncSlowScroll() {
    if (active && slowScrollEnabled) {
      if (scrollMode === "glide") {
        releaseSlowScrollBaseline()
        if (ownedGlideTokens.length > 0 || glideBindInFlight) return
        var glideCmd = Model.buildVerifiedBindCommand(Model.GLIDE_SHORTCUTS, { requireAll: true, scrollDelayMs: 18 })
        if (!glideCmd) return
        glideBindInFlight = true
        enqueueHyprOp(glideCmd, function(exitCode, stdout, stale) {
          root.glideBindInFlight = false
          if (stale || exitCode !== 0) return
          var res = Model.parseVerifiedBindResult(stdout)
          if (!res) return
          if (!res.ok) {
            if (res.occupied && root.active && root.slowScrollEnabled && !root.scrollBaseline)
              root.enqueueSlowScrollCapture()
            return
          }
          if (root.active && root.slowScrollEnabled && root.scrollMode === "glide") {
            root.ownedGlideTokens = res.owned
            root.baseScrollEventDelay = res.baseDelay
          } else {
            var undoCmd = Model.buildVerifiedUnbindCommand(res.owned, Model.buildScrollDelayRestoreLua(res.baseDelay))
            if (undoCmd) root.enqueueHyprOp(undoCmd, null)
          }
        })
      } else {
        releaseGlideBindings()
        if (scrollBaseline) {
          enqueueHyprEval(Model.buildScrollApplyLua(scrollBaseline, scrollSpeed))
        } else {
          enqueueSlowScrollCapture()
        }
      }
      return
    }
    releaseGlideBindings()
    releaseSlowScrollBaseline()
  }

  function glideByDirection(direction) {
    if (!active) return "inactive"
    var dir = direction > 0 ? 1 : -1
    if (adjusting) {
      resizeByDelta(0, -dir * lineHeight)
      return "resized"
    }
    var step = Model.glideStepPx(scrollSpeed, lineHeight)
    var topBound = Model.clamp(paneTop, 0, Math.max(0, screenHeight - apertureHeight))
    var rawBottom = paneBottom > topBound + apertureHeight + 8 ? paneBottom : screenHeight
    var bottomBound = Model.clamp(rawBottom, topBound + apertureHeight, screenHeight)
    var maxY = Math.max(topBound, bottomBound - apertureHeight)
    var now = Date.now()

    if (dir > 0 && apertureY >= maxY - 3) {
      if (edgePushDir !== 1) {
        edgePushDir = 1
        edgePushCount = 1
      } else {
        edgePushCount += 1
      }
      if (edgePushCount >= 3 && now - lastPageTurnMs >= 450) {
        edgePushCount = 0
        lastPageTurnMs = now
        enqueueHyprEval(Model.buildPageTurnLua(1))
        apertureY = Math.round(Model.clamp(topBound + Math.min(20, lineHeight), topBound, maxY))
        scheduleSave()
        return "page_down"
      }
      return "edge_bottom"
    }

    if (dir < 0 && apertureY <= topBound + 3) {
      if (edgePushDir !== -1) {
        edgePushDir = -1
        edgePushCount = 1
      } else {
        edgePushCount += 1
      }
      if (edgePushCount >= 3 && now - lastPageTurnMs >= 450) {
        edgePushCount = 0
        lastPageTurnMs = now
        enqueueHyprEval(Model.buildPageTurnLua(-1))
        apertureY = Math.round(Model.clamp(maxY - Math.min(20, lineHeight), topBound, maxY))
        scheduleSave()
        return "page_up"
      }
      return "edge_top"
    }

    edgePushCount = 0
    edgePushDir = 0
    apertureY = Math.round(Model.clamp(apertureY + dir * step, topBound, maxY))
    initialized = true
    if (activeAppKey) {
      profiles = Model.upsertProfile(profiles, activeAppKey, currentLayout(), screenWidth, screenHeight)
    }
    scheduleSave()
    return "ok"
  }

  function setHeight(nextHeight) {
    applyRect(Model.resizeCenteredHeight(currentRect(), nextHeight, screenWidth, screenHeight), true)
  }

  function setLines(count) {
    rememberPrevious()
    setHeight(Model.heightForLines(count, lineHeight))
  }

  function nudge(dx, dy) {
    applyRect(Model.nudgeRect(currentRect(), dx, dy, mode === "band", screenWidth, screenHeight), true)
  }

  function resizeByDelta(dw, dh) {
    applyRect(Model.resizeRectByDelta(currentRect(), dw, dh, mode === "band", screenWidth, screenHeight), true)
  }

  function snapToActiveWindow() {
    if (!snapProcess.running) snapProcess.running = true
  }

  function updatePaneBoundsFromWindow(parsed) {
    if (!parsed || !Array.isArray(parsed.at) || !Array.isArray(parsed.size)) {
      paneTop = 0
      paneBottom = screenHeight
      return
    }
    var localY = Model.finiteNumber(parsed.at[1], 0) - monitorY
    var winH = Model.finiteNumber(parsed.size[1], screenHeight)
    if (winH >= Model.MIN_HEIGHT) {
      paneTop = Model.clamp(localY, 0, screenHeight)
      paneBottom = Model.clamp(localY + winH, paneTop + Model.MIN_HEIGHT, screenHeight)
    } else {
      paneTop = 0
      paneBottom = screenHeight
    }
  }

  function applyActivateOutput(raw) {
    var trimmed = String(raw || "").trim()
    if (!trimmed) return
    try {
      var parsed = JSON.parse(trimmed)
      updatePaneBoundsFromWindow(parsed)
      var appKey = Model.normalizeAppKey(parsed && (parsed.class || parsed.initialClass))
      activeAppKey = appKey
      if (appKey && profiles && profiles[appKey]) {
        var saved = Model.normalizeLayout(profiles[appKey], screenWidth, screenHeight)
        if (saved) {
          mode = saved.mode
          apertureX = saved.x
          apertureY = saved.y
          apertureWidth = saved.width
          apertureHeight = saved.height
          initialized = true
          return
        }
      }
      if (!initialized && mode === "box") {
        var snapped = Model.snapToWindowRect(currentRect(), parsed, monitorX, monitorY, screenWidth, screenHeight)
        if (snapped) applyRect(snapped, true)
      }
    } catch (e) {}
  }

  function applySnapOutput(raw) {
    var trimmed = String(raw || "").trim()
    if (!trimmed) return
    try {
      var parsed = JSON.parse(trimmed)
      updatePaneBoundsFromWindow(parsed)
      var appKey = Model.normalizeAppKey(parsed && (parsed.class || parsed.initialClass))
      if (appKey) activeAppKey = appKey
      var snapped = Model.snapToWindowRect(currentRect(), parsed, monitorX, monitorY, screenWidth, screenHeight)
      if (!snapped) return
      rememberPrevious()
      mode = "box"
      applyRect(snapped, true)
    } catch (e) {}
  }

  function applyCursorOutput(raw) {
    if (!active || !followCursor || adjusting) return
    var trimmed = String(raw || "").trim()
    if (!trimmed) return
    try {
      var parsed = JSON.parse(trimmed)
      if (parsed && parsed.y !== undefined) {
        apertureY = Model.followCursorY(parsed.y, monitorY, apertureHeight, screenHeight)
      }
    } catch (e) {}
  }

  function statusJson() {
    return JSON.stringify({
      active: active,
      adjusting: adjusting,
      mode: mode,
      appKey: activeAppKey,
      hasPrevious: hasPrevious,
      x: Math.round(apertureX),
      y: Math.round(apertureY),
      width: Math.round(apertureWidth),
      height: Math.round(apertureHeight),
      lines: approxLines,
      dimOpacity: dimOpacity,
      feather: feather,
      blurEnabled: blurEnabled,
      showGrip: showGrip,
      followCursor: followCursor,
      shortcutsEnabled: shortcutsEnabled,
      ownedShortcuts: ownedShortcutTokens.length,
      ownedGlide: ownedGlideTokens.length,
      scrollMode: scrollMode,
      slowScrollEnabled: slowScrollEnabled,
      scrollSpeed: scrollSpeed
    })
  }

  Component.onDestruction: {
    var allOwned = ownedShortcutTokens.concat(ownedGlideTokens)
    var restoreParts = []
    var delayLua = Model.buildScrollDelayRestoreLua(baseScrollEventDelay)
    if (delayLua) restoreParts.push(delayLua)
    if (scrollBaseline) {
      var scrollLua = Model.buildScrollRestoreLua(scrollBaseline)
      if (scrollLua) restoreParts.push(scrollLua)
    }
    if (blurBaseline) {
      var blurLua = Model.buildBlurRestoreLua(blurBaseline)
      if (blurLua) restoreParts.push(blurLua)
    }
    ownedShortcutTokens = []
    ownedGlideTokens = []
    baseScrollEventDelay = null
    scrollBaseline = null
    blurBaseline = null
    hyprOpQueue = []
    var cleanupCmd = Model.buildVerifiedUnbindCommand(allOwned, restoreParts.join("; "))
    if (cleanupCmd) Quickshell.execDetached(cleanupCmd)
  }

  Component.onCompleted: {
    var mon = Hyprland.focusedMonitor
    if (mon && mon.width > 0 && mon.height > 0) {
      var scale = mon.scale > 0 ? mon.scale : 1
      screenWidth = Math.round(mon.width / scale)
      screenHeight = Math.round(mon.height / scale)
      monitorX = mon.x || 0
      monitorY = mon.y || 0
    } else if (Quickshell.screens.length > 0 && Quickshell.screens[0].width > 0) {
      screenWidth = Quickshell.screens[0].width
      screenHeight = Quickshell.screens[0].height
    }
    applyStateObject(Model.defaultState(screenWidth, screenHeight))
    stateLoaded = true
    applyLayerRules()
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!event || event.name !== "configreloaded") return
      root.hyprOpGeneration += 1
      root.hyprOpQueue = []
      root.shortcutBindInFlight = false
      root.glideBindInFlight = false
      root.scrollCaptureInFlight = false
      root.blurCaptureInFlight = false
      root.ownedShortcutTokens = []
      root.ownedGlideTokens = []
      root.baseScrollEventDelay = null
      root.scrollBaseline = null
      root.blurBaseline = null
      root.applyLayerRules()
      if (root.shortcutsEnabled) root.syncOptInShortcuts()
      if (root.active) {
        root.syncBlurSettings()
        root.syncSlowScroll()
      }
    }
  }

  FileView {
    id: stateFile
    path: root.statePath
    watchChanges: false
    atomicWrites: true
    printErrors: false
    onLoaded: {
      root.applyStateObject(Model.parseStateJson(text(), root.screenWidth, root.screenHeight))
      root.stateLoaded = true
      root.applyLayerRules()
      root.syncOptInShortcuts()
    }
  }

  Timer {
    id: saveTimer
    interval: 250
    repeat: false
    onTriggered: root.flushSave()
  }

  Process {
    id: mkdirProcess
    command: ["mkdir", "-p", root.stateDir]
    onExited: function(exitCode) {
      if (exitCode === 0) stateFile.setText(root.serializedState())
    }
  }

  Process {
    id: hyprOpProcess
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.hyprOpOutput = text
        root.hyprOpStreamDone = true
        root.finishCurrentHyprOp()
      }
    }
    onExited: function(exitCode) {
      root.hyprOpExitCode = exitCode
      root.hyprOpExited = true
      root.finishCurrentHyprOp()
    }
  }

  Process {
    id: activateProcess
    command: ["hyprctl", "activewindow", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyActivateOutput(text)
    }
  }

  Process {
    id: snapProcess
    command: ["hyprctl", "activewindow", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applySnapOutput(text)
    }
  }

  Process {
    id: cursorProcess
    command: ["hyprctl", "cursorpos", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyCursorOutput(text)
    }
  }

  Timer {
    id: followTimer
    interval: 32
    repeat: true
    running: root.active && root.followCursor && !root.adjusting
    onTriggered: if (!cursorProcess.running) cursorProcess.running = true
  }

  FocusOverlay {
    id: overlay
    service: root
  }

  ShellIpc {
    id: ipcHandler
    target: "focuslens"

    function toggle(): string {
      root.toggleActive()
      return root.active ? "on" : "off"
    }

    function on(): string {
      root.setActive(true)
      return "on"
    }

    function off(): string {
      root.setActive(false)
      return "off"
    }

    function adjust(): string {
      root.toggleAdjusting()
      return root.adjusting ? "adjusting" : "reading"
    }

    function done(): string {
      root.setAdjusting(false)
      return "reading"
    }

    function snap(): string {
      if (!root.active) root.setActive(true)
      root.snapToActiveWindow()
      return "ok"
    }

    function restore(): string {
      return root.restorePrevious() ? "ok" : "none"
    }

    function mode(nextMode: string): string {
      root.setMode(nextMode || "toggle")
      return root.mode
    }

    function follow(stateArg: string): string {
      var val = String(stateArg || "toggle").toLowerCase()
      if (val === "on" || val === "true") root.setFollowCursor(true)
      else if (val === "off" || val === "false") root.setFollowCursor(false)
      else root.setFollowCursor(!root.followCursor)
      return root.followCursor ? "on" : "off"
    }

    function blur(stateArg: string): string {
      var val = String(stateArg || "toggle").toLowerCase()
      if (val === "on" || val === "true") root.setBlurEnabled(true)
      else if (val === "off" || val === "false") root.setBlurEnabled(false)
      else root.setBlurEnabled(!root.blurEnabled)
      return root.blurEnabled ? "on" : "off"
    }

    function grip(stateArg: string): string {
      var val = String(stateArg || "toggle").toLowerCase()
      if (val === "on" || val === "true") root.setShowGrip(true)
      else if (val === "off" || val === "false") root.setShowGrip(false)
      else root.setShowGrip(!root.showGrip)
      return root.showGrip ? "on" : "off"
    }

    function shortcuts(stateArg: string): string {
      var val = String(stateArg || "toggle").toLowerCase()
      if (val === "on" || val === "true") root.setShortcutsEnabled(true)
      else if (val === "off" || val === "false") root.setShortcutsEnabled(false)
      else root.setShortcutsEnabled(!root.shortcutsEnabled)
      return root.shortcutsEnabled ? "on" : "off"
    }

    function lines(count: string): string {
      root.setLines(Number(count))
      return String(root.approxLines)
    }

    function dim(percent: string): string {
      var n = Number(percent)
      root.setDimOpacity(n > 1 ? n / 100 : n)
      return String(Math.round(root.dimOpacity * 100))
    }

    function feather(px: string): string {
      root.setFeather(Number(px))
      return String(root.feather)
    }

    function nudge(dx: string, dy: string): string {
      root.nudge(Number(dx), Number(dy))
      return "ok"
    }

    function resize(dw: string, dh: string): string {
      root.resizeByDelta(Number(dw), Number(dh))
      return "ok"
    }

    function scrollMove(dy: string): string {
      if (!root.active) return "inactive"
      root.nudge(0, Number(dy))
      return "ok"
    }

    function scrollResize(dh: string): string {
      if (!root.active) return "inactive"
      root.resizeByDelta(0, Number(dh))
      return "ok"
    }

    function slowScroll(stateArg: string): string {
      var val = String(stateArg || "toggle").toLowerCase()
      if (val === "on" || val === "true") root.setSlowScrollEnabled(true)
      else if (val === "off" || val === "false") root.setSlowScrollEnabled(false)
      else root.setSlowScrollEnabled(!root.slowScrollEnabled)
      return root.slowScrollEnabled ? "on" : "off"
    }

    function scrollSpeed(percent: string): string {
      var n = Number(percent)
      root.setScrollSpeed(n > 1 ? n / 100 : n)
      return String(Math.round(root.scrollSpeed * 100))
    }

    function scrollMode(nextMode: string): string {
      root.setScrollMode(nextMode || "toggle")
      return root.scrollMode
    }

    function glide(dir: string): string {
      return root.glideByDirection(Number(dir))
    }

    function status(): string {
      return root.statusJson()
    }

    function ping(): string {
      return "ok"
    }
  }
}
