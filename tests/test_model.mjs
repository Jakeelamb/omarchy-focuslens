import assert from "node:assert/strict"
import { execFileSync, spawn } from "node:child_process"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import vm from "node:vm"

const modelPath = path.resolve(path.dirname(new URL(import.meta.url).pathname), "../FocusLensModel.js")
const rawSource = fs.readFileSync(modelPath, "utf8").replace(/^\.pragma library\s*\n/, "")
const ctx = {}
vm.createContext(ctx)
vm.runInContext(rawSource, ctx, { filename: modelPath })

{
  const s = ctx.defaultState(1920, 1080)
  assert.equal(s.mode, "box")
  assert.equal(s.height, 156)
  assert.equal(ctx.linesForHeight(s.height, s.lineHeight), 5)
  assert.equal(s.x, Math.round((1920 - s.width) / 2))
  assert.equal(s.y, Math.round((1080 - s.height) / 2))
  assert.equal(s.blurEnabled, true)
  assert.equal(s.showGrip, true)
  assert.equal(s.followCursor, false)
  assert.equal(s.initialized, false)
}

{
  assert.equal(ctx.heightForLines(3, 28), 100)
  assert.equal(ctx.heightForLines(5, 28), 156)
  assert.equal(ctx.heightForLines(8, 28), 240)
  assert.equal(ctx.heightForLines(0, 28), 44)
  assert.equal(ctx.linesForHeight(40, 28), 1)
  assert.equal(ctx.linesForHeight(240, 28), 8)
}

{
  const parsed = ctx.parseStateJson(JSON.stringify({
    mode: "band",
    x: -50,
    y: 5000,
    width: 10,
    height: 10,
    lineHeight: 999,
    dimOpacity: 2.5,
    feather: -10,
    cornerRadius: 200,
    blurEnabled: false,
    showGrip: false,
    followCursor: true,
    initialized: true
  }), 1920, 1080)
  assert.equal(parsed.mode, "band")
  assert.equal(parsed.width, ctx.MIN_WIDTH)
  assert.equal(parsed.height, ctx.MIN_HEIGHT)
  assert.equal(parsed.x, 0)
  assert.equal(parsed.y, 1080 - ctx.MIN_HEIGHT)
  assert.equal(parsed.lineHeight, 64)
  assert.equal(parsed.dimOpacity, 0.92)
  assert.equal(parsed.feather, 0)
  assert.equal(parsed.cornerRadius, 48)
  assert.equal(parsed.blurEnabled, false)
  assert.equal(parsed.showGrip, false)
  assert.equal(parsed.followCursor, true)
  assert.equal(parsed.initialized, true)
}

{
  const fallback = ctx.parseStateJson("{not valid json", 1440, 900)
  assert.equal(fallback.mode, "box")
  assert.equal(fallback.height, 156)
  const oversized = ctx.parseStateJson("x".repeat(20000), 1440, 900)
  assert.equal(oversized.mode, "box")
  assert.equal(oversized.dimOpacity, 0.64)
}

const sameObj = (a, b) => assert.deepEqual({ ...a }, b)

{
  const start = { x: 300, y: 400, width: 800, height: 156 }
  const moved = ctx.applyHandleDrag(start, "move", 50, -40, false, 1920, 1080)
  sameObj(moved, { x: 350, y: 360, width: 800, height: 156 })

  const bandMoved = ctx.applyHandleDrag(start, "move", 120, 30, true, 1920, 1080)
  sameObj(bandMoved, { x: 300, y: 430, width: 800, height: 156 })

  const northClamped = ctx.applyHandleDrag(start, "n", 0, 500, false, 1920, 1080)
  assert.equal(northClamped.height, ctx.MIN_HEIGHT)
  assert.equal(northClamped.y, start.y + start.height - ctx.MIN_HEIGHT)

  const nwResized = ctx.applyHandleDrag(start, "nw", -40, -30, false, 1920, 1080)
  sameObj(nwResized, { x: 260, y: 370, width: 840, height: 186 })

  const bandWestIgnored = ctx.applyHandleDrag(start, "nw", -40, -30, true, 1920, 1080)
  sameObj(bandWestIgnored, { x: 300, y: 370, width: 800, height: 186 })

  const seClamped = ctx.applyHandleDrag(start, "se", 5000, 5000, false, 1920, 1080)
  assert.equal(seClamped.x + seClamped.width, 1920)
  assert.equal(seClamped.y + seClamped.height, 1080)
}

{
  const rect = { x: 200, y: 300, width: 600, height: 156 }
  const centered = ctx.resizeCenteredHeight(rect, 240, 1920, 1080)
  assert.equal(centered.height, 240)
  assert.equal(centered.y, 258)

  const grown = ctx.resizeRectByDelta(rect, 40, 20, false, 1920, 1080)
  sameObj(grown, { x: 180, y: 290, width: 640, height: 176 })

  const bandGrown = ctx.resizeRectByDelta(rect, 40, 20, true, 1920, 1080)
  sameObj(bandGrown, { x: 200, y: 290, width: 600, height: 176 })

  const nudged = ctx.nudgeRect(rect, -500, -500, false, 1920, 1080)
  sameObj(nudged, { x: 0, y: 0, width: 600, height: 156 })
}

{
  const current = { x: 0, y: 0, width: 500, height: 156 }
  const snapped = ctx.snapToWindowRect(
    current,
    { at: [2020, 100], size: [900, 800] },
    1920,
    0,
    1920,
    1080
  )
  sameObj(snapped, { x: 108, y: 422, width: 884, height: 156 })

  const invalid = ctx.snapToWindowRect(current, { at: [0, 0], size: [40, 20] }, 0, 0, 1920, 1080)
  assert.equal(invalid, null)
}

{
  assert.equal(ctx.followCursorY(500, 0, 156, 1080), 422)
  assert.equal(ctx.followCursorY(10, 0, 156, 1080), 0)
  assert.equal(ctx.followCursorY(2000, 0, 156, 1080), 924)
  assert.equal(ctx.followCursorY(1580, 1080, 156, 1080), 422)
}

{
  const normalGrip = ctx.gripGeometry({ x: 300, y: 400, width: 800, height: 156 }, false, 1920, 1080, 18, 52)
  assert.equal(normalGrip.x, 1110)
  assert.equal(normalGrip.y, 452)

  const rightEdgeGrip = ctx.gripGeometry({ x: 1000, y: 400, width: 920, height: 156 }, false, 1920, 1080, 18, 52)
  assert.ok(rightEdgeGrip.x + rightEdgeGrip.width <= 1920)
  assert.equal(rightEdgeGrip.x, 1892)

  const bandGrip = ctx.gripGeometry({ x: 0, y: 400, width: 1920, height: 156 }, true, 1920, 1080, 18, 52)
  assert.equal(bandGrip.x, 1890)
}

{
  const belowHud = ctx.hudPosition({ x: 400, y: 300, width: 800, height: 156 }, 1920, 1080, 420, 48)
  assert.equal(belowHud.y, 472)
  assert.equal(belowHud.x, 590)

  const aboveHud = ctx.hudPosition({ x: 400, y: 900, width: 800, height: 156 }, 1920, 1080, 420, 48)
  assert.equal(aboveHud.y, 836)
}

{
  const handles = ctx.edgeHandlesGeometry({ x: 300, y: 400, width: 800, height: 156 }, false, 1920, 1080, 18, 58)
  assert.equal(handles.top.y, 376)
  assert.equal(handles.bottom.y, 562)
  assert.equal(handles.left.x, 276)
  assert.equal(handles.right.x, 1106)
  assert.equal(handles.top.x + handles.top.width / 2, handles.bottom.x + handles.bottom.width / 2)

  const edgeClamped = ctx.edgeHandlesGeometry({ x: 0, y: 0, width: 1920, height: 1080 }, false, 1920, 1080, 18, 58)
  assert.ok(edgeClamped.top.y >= 4)
  assert.ok(edgeClamped.left.x >= 4)
  assert.ok(edgeClamped.bottom.y + edgeClamped.bottom.height <= 1076)
  assert.ok(edgeClamped.right.x + edgeClamped.right.width <= 1916)
}

{
  assert.equal(ctx.isSubstantialDrag(100, 100, 110, 110), false)
  assert.equal(ctx.isSubstantialDrag(100, 100, 140, 110), false)
  assert.equal(ctx.isSubstantialDrag(100, 100, 130, 130), true)

  const drawn = ctx.rectFromDragPoints(1100, 620, 420, 440, 1920, 1080)
  sameObj(drawn, { x: 420, y: 440, width: 680, height: 180 })

  const tinyDrawn = ctx.rectFromDragPoints(500, 500, 510, 505, 1920, 1080)
  sameObj(tinyDrawn, { x: 500, y: 500, width: ctx.MIN_WIDTH, height: ctx.MIN_HEIGHT })
}

{
  assert.equal(ctx.normalizeAppKey("  Herdr / Main  "), "herdrmain")
  assert.equal(ctx.normalizeAppKey("google-chrome"), "google-chrome")

  let profiles = {}
  profiles = ctx.upsertProfile(profiles, "herdr", { mode: "box", x: 600, y: 300, width: 1100, height: 156 }, 1920, 1080)
  profiles = ctx.upsertProfile(profiles, "google-chrome", { mode: "box", x: 300, y: 200, width: 900, height: 212 }, 1920, 1080)
  sameObj(profiles.herdr, { mode: "box", x: 600, y: 300, width: 1100, height: 156 })
  sameObj(profiles["google-chrome"], { mode: "box", x: 300, y: 200, width: 900, height: 212 })

  const roundTrip = ctx.parseStateJson(JSON.stringify({
    mode: "box",
    x: 600,
    y: 300,
    width: 1100,
    height: 156,
    profiles,
    previous: { mode: "band", x: 0, y: 400, width: 1920, height: 156 }
  }), 1920, 1080)
  sameObj(roundTrip.profiles.herdr, { mode: "box", x: 600, y: 300, width: 1100, height: 156 })
  sameObj(roundTrip.previous, { mode: "band", x: 0, y: 400, width: 1920, height: 156 })
}

{
  assert.equal(ctx.sanitizeAddress("0x5605b90af810"), "0x5605b90af810")
  assert.equal(ctx.sanitizeAddress("0x123; os.execute('rm')"), "")
  assert.equal(ctx.scaleScrollFactor(1.0, 0.25), 0.25)
  assert.equal(ctx.scaleScrollFactor(0.2, 0.25), 0.05)
  assert.equal(ctx.scaleScrollFactor(0.05, 0.1), 0.02)

  const baseline = ctx.parseScrollBaseline(JSON.stringify({
    mouse: 1.0,
    touchpad: 0.4,
    windows: {
      "0x5605b90af810": { touchpad: 0.4, mouse: 1.0 },
      "0x5605b90af999": { touchpad: 1.5, mouse: 1.0 },
      "0x5605b90afabc": { touchpad: 0.2, mouse: 0.8 },
      "bad;injection": { touchpad: 1.5, mouse: 1.0 }
    }
  }))
  assert.equal(baseline.mouse, 1.0)
  assert.equal(baseline.touchpad, 0.4)
  assert.equal(Object.keys(baseline.windows).length, 2)
  assert.equal(baseline.windows["0x5605b90af810"], undefined)
  sameObj(baseline.windows["0x5605b90af999"], { touchpad: 1.5 })
  sameObj(baseline.windows["0x5605b90afabc"], { touchpad: 0.2, mouse: 0.8 })

  const applyLua = ctx.buildScrollApplyLua(baseline, 0.25)
  assert.ok(applyLua.includes("scroll_factor = 0.25"))
  assert.ok(applyLua.includes("touchpad = { scroll_factor = 0.1 }"))
  assert.ok(applyLua.includes('prop = "scroll_touchpad", value = "0.375", window = "address:0x5605b90af999"'))
  assert.ok(applyLua.includes('prop = "scroll_touchpad", value = "0.05", window = "address:0x5605b90afabc"'))
  assert.ok(applyLua.includes('prop = "scroll_mouse", value = "0.2", window = "address:0x5605b90afabc"'))
  assert.ok(!applyLua.includes("bad;injection"))

  const restoreLua = ctx.buildScrollRestoreLua(baseline)
  assert.ok(restoreLua.includes("scroll_factor = 1"))
  assert.ok(restoreLua.includes("touchpad = { scroll_factor = 0.4 }"))
  assert.ok(restoreLua.includes('prop = "scroll_touchpad", value = "1.5", window = "address:0x5605b90af999"'))
  assert.ok(restoreLua.includes('prop = "scroll_touchpad", value = "0.2", window = "address:0x5605b90afabc"'))
  assert.ok(restoreLua.includes('prop = "scroll_mouse", value = "0.8", window = "address:0x5605b90afabc"'))
}

{
  assert.equal(ctx.glideStepPx(0.30, 28), 21)
  assert.equal(ctx.glideStepPx(0.08, 28), 11)
  assert.equal(ctx.glideStepPx(1.0, 28), 53)

  const occupiedBinds = [
    { modmask: 64, key: "R", submap: "", dispatcher: "HL.Dispatcher(exec_cmd)", arg: "99", description: "User custom R" },
    { modmask: 0, key: "mouse_down", submap: "other_submap", dispatcher: "exec", arg: "x", description: "" },
    { modmask: 68, key: "mouse_up", submap: "", dispatcher: "exec", arg: "y", description: "User zoom" }
  ]
  assert.equal(ctx.isBindingOccupied(occupiedBinds, 64, "r"), true)
  assert.equal(ctx.isBindingOccupied(occupiedBinds, 65, "r"), false)
  assert.equal(ctx.isBindingOccupied(occupiedBinds, 0, "mouse_down"), false)

  const freeOptIn = ctx.selectFreeBindings(ctx.OPT_IN_SHORTCUTS, occupiedBinds)
  assert.equal(freeOptIn.length, ctx.OPT_IN_SHORTCUTS.length - 2)
  assert.ok(!freeOptIn.some((s) => s.combo === "SUPER + R"))
  assert.ok(!freeOptIn.some((s) => s.combo === "SUPER + CTRL + mouse_up"))

  assert.equal(ctx.sanitizeCombo("SUPER + SHIFT + R"), "SUPER + SHIFT + R")
  assert.equal(ctx.sanitizeCombo('SUPER + R"); os.execute("x'), "")

  const afterBind = [
    { modmask: 64, key: "R", submap: "", dispatcher: "HL.Dispatcher(exec_cmd)", arg: "405", description: "Toggle FocusLens" },
    { modmask: 65, key: "R", submap: "", dispatcher: "HL.Dispatcher(exec_cmd)", arg: "410", description: "Adjust FocusLens window" }
  ]
  const owned = ctx.captureOwnedTokens(ctx.OPT_IN_SHORTCUTS.slice(0, 2), afterBind)
  assert.equal(owned.length, 2)
  assert.equal(owned[0].arg, "405")
  assert.equal(owned[1].arg, "410")

  const mutatedBinds = [
    { modmask: 64, key: "R", submap: "", dispatcher: "HL.Dispatcher(exec_cmd)", arg: "999", description: "Toggle FocusLens" },
    { modmask: 65, key: "R", submap: "", dispatcher: "HL.Dispatcher(exec_cmd)", arg: "410", description: "Adjust FocusLens window" }
  ]
  const stillOwned = ctx.filterStillOwnedTokens(owned, mutatedBinds)
  assert.equal(stillOwned.length, 1)
  assert.equal(stillOwned[0].combo, "SUPER + SHIFT + R")

  const coexistingBinds = [
    { modmask: 65, key: "R", submap: "", dispatcher: "HL.Dispatcher(exec_cmd)", arg: "410", description: "Adjust FocusLens window" },
    { modmask: 65, key: "R", submap: "", dispatcher: "exec", arg: "user-cmd", description: "User extra bind" }
  ]
  assert.equal(ctx.filterStillOwnedTokens(owned, coexistingBinds).length, 0)

  const bindCmd = ctx.buildVerifiedBindCommand(ctx.GLIDE_SHORTCUTS, { requireAll: true, scrollDelayMs: 18 })
  assert.equal(bindCmd[0], "bash")
  assert.equal(bindCmd[5], "1")
  assert.equal(bindCmd[6], "18")

  const parsedBind = ctx.parseVerifiedBindResult(JSON.stringify({
    ok: true,
    occupied: false,
    baseDelay: 250,
    owned: [{ combo: "mouse_down", modmask: 0, key: "mouse_down", dispatcher: "HL.Dispatcher(exec_cmd)", arg: "501", description: "FocusLens glide down" }]
  }))
  assert.equal(parsedBind.ok, true)
  assert.equal(parsedBind.baseDelay, 250)
  assert.equal(parsedBind.owned.length, 1)
  assert.equal(parsedBind.owned[0].arg, "501")

  const unbindCmd = ctx.buildVerifiedUnbindCommand(owned, ctx.buildScrollDelayRestoreLua(250))
  assert.equal(unbindCmd[0], "bash")
  assert.ok(unbindCmd[4].includes("405"))
  assert.ok(unbindCmd[5].includes("scroll_event_delay = 250"))
  assert.equal(ctx.buildVerifiedUnbindCommand([], ""), null)

  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "focuslens-test-"))
  try {
    const runtimeRoot = path.join(tmpDir, "run")
    fs.mkdirSync(runtimeRoot, { recursive: true })
    const evalLog = path.join(tmpDir, "eval.log")
    const bindsStateFile = path.join(tmpDir, "binds.json")
    fs.writeFileSync(bindsStateFile, JSON.stringify([
      { modmask: 64, key: "R", submap: "", dispatcher: "HL.Dispatcher(exec_cmd)", arg: "999", description: "Toggle FocusLens" },
      { modmask: 65, key: "R", submap: "", dispatcher: "HL.Dispatcher(exec_cmd)", arg: "410", description: "Adjust FocusLens window" }
    ]))
    const fakeHyprctl = path.join(tmpDir, "hyprctl")
    fs.writeFileSync(fakeHyprctl, `#!/bin/bash
if [[ $1 == "binds" ]]; then
  cat "${bindsStateFile}"
  exit 0
fi
if [[ $1 == "getoption" && $2 == "binds:scroll_event_delay" ]]; then
  echo '{"int": 250}'
  exit 0
fi
if [[ $1 == "getoption" && $2 == "input:scroll_factor" ]]; then
  echo '{"float": 1.0}'
  exit 0
fi
if [[ $1 == "getoption" && $2 == "input:touchpad:scroll_factor" ]]; then
  echo '{"float": 0.4}'
  exit 0
fi
if [[ $1 == "getoption" && $2 == "decoration:blur:enabled" ]]; then
  echo '{"bool": false}'
  exit 0
fi
if [[ $1 == "getoption" && $2 == "decoration:blur:proportional" ]]; then
  echo '{"bool": false}'
  exit 0
fi
if [[ $1 == "clients" ]]; then
  echo '[]'
  exit 0
fi
if [[ $1 == "eval" ]]; then
  if [[ -n \${FAKE_BIND_SLEEP:-} && $2 == *"hl.bind("* ]]; then
    sleep "\${FAKE_BIND_SLEEP}"
    cat <<'JSON' > "${bindsStateFile}"
[
  {"modmask":0,"key":"mouse_down","submap":"","dispatcher":"HL.Dispatcher(exec_cmd)","arg":"701","description":"FocusLens glide down"},
  {"modmask":0,"key":"mouse_up","submap":"","dispatcher":"HL.Dispatcher(exec_cmd)","arg":"702","description":"FocusLens glide up"}
]
JSON
  fi
  printf '%s\n' "$2" >> "${evalLog}"
  exit 0
fi
exit 0
`, { mode: 0o755 })
    const testEnv = { ...process.env, PATH: `${tmpDir}:${process.env.PATH}`, XDG_RUNTIME_DIR: runtimeRoot }
    execFileSync(unbindCmd[0], unbindCmd.slice(1), { env: testEnv, stdio: "pipe" })
    const logged = fs.readFileSync(evalLog, "utf8").trim()
    assert.ok(!logged.includes('hl.unbind("SUPER + R")'))
    assert.ok(logged.includes('hl.unbind("SUPER + SHIFT + R")'))
    assert.ok(logged.includes("scroll_event_delay = 250"))

    fs.writeFileSync(evalLog, "")
    fs.writeFileSync(bindsStateFile, "[]")
    const scrollApplyCmd = ctx.buildScrollApplyCommand(0.25)
    execFileSync(scrollApplyCmd[0], scrollApplyCmd.slice(1), { env: testEnv, stdio: "pipe" })
    const blurEnableCmd = ctx.buildBlurEnableCommand()
    execFileSync(blurEnableCmd[0], blurEnableCmd.slice(1), { env: testEnv, stdio: "pipe" })

    const glideBindCmd = ctx.buildVerifiedBindCommand(ctx.GLIDE_SHORTCUTS, { bucket: "glide", requireAll: true, scrollDelayMs: 18 })
    const teardownCmd = ctx.buildFinalTeardownCommand([], null, null, null)
    const bindChild = spawn(glideBindCmd[0], glideBindCmd.slice(1), {
      env: { ...testEnv, FAKE_BIND_SLEEP: "0.2" },
      stdio: "pipe"
    })
    await new Promise((r) => setTimeout(r, 50))
    const teardownChild = spawn(teardownCmd[0], teardownCmd.slice(1), {
      env: testEnv,
      stdio: "pipe"
    })
    const [bindCode, teardownCode] = await Promise.all([
      new Promise((r) => bindChild.on("exit", r)),
      new Promise((r) => teardownChild.on("exit", r))
    ])
    assert.equal(bindCode, 0)
    assert.equal(teardownCode, 0)
    const finalLog = fs.readFileSync(evalLog, "utf8")
    const lines = finalLog.trim().split("\n")
    const lastLine = lines[lines.length - 1]
    assert.ok(lastLine.includes('hl.unbind("mouse_down")'))
    assert.ok(lastLine.includes('hl.unbind("mouse_up")'))
    assert.ok(lastLine.includes("scroll_event_delay = 250"))
    assert.ok(lastLine.includes("scroll_factor = 1"))
    assert.ok(lastLine.includes("enabled = false"))
    assert.equal(fs.existsSync(path.join(runtimeRoot, "focuslens", "runtime.json")), false)
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true })
  }

  assert.ok(ctx.buildPageTurnLua(1).includes('key = "Page_Down"'))
  assert.ok(ctx.buildPageTurnLua(-1).includes('key = "Page_Up"'))

  const stepMid = ctx.dampStep(100, 200, 0.016, 13.5)
  assert.ok(stepMid > 115 && stepMid < 125)
  assert.equal(ctx.dampStep(199.9, 200, 0.016, 13.5), 200)

  const layerLua = ctx.buildLayerRulesLua(true)
  assert.ok(layerLua.includes("^omarchy-focuslens-blur$"))
  assert.ok(!layerLua.includes("hl.bind"))
  assert.ok(!layerLua.includes("hl.unbind"))

  const blurOffBase = ctx.parseBlurBaseline(JSON.stringify({ enabled: false, proportional: false, hasProportional: true }))
  assert.ok(ctx.buildBlurEnableLua(blurOffBase).includes("enabled = true"))
  assert.ok(ctx.buildBlurEnableLua(blurOffBase).includes("proportional = true"))
  assert.ok(ctx.buildBlurRestoreLua(blurOffBase).includes("enabled = false"))
  assert.ok(ctx.buildBlurRestoreLua(blurOffBase).includes("proportional = false"))

  const blurAlreadyOn = ctx.parseBlurBaseline(JSON.stringify({ enabled: true, proportional: true, hasProportional: true }))
  assert.equal(ctx.buildBlurEnableLua(blurAlreadyOn), "")
  assert.equal(ctx.buildBlurRestoreLua(blurAlreadyOn), "")
}

console.log("test_model.mjs: all assertions passed")
