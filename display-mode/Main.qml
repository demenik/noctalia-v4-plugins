import QtQuick
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.Services.Compositor
import qs.Services.UI

Item {
  id: root

  property var pluginApi: null

  readonly property bool isHyprland: CompositorService.isHyprland
  readonly property var modes: ["internal", "mirror", "extend", "external"]
  // Which display's resolution a mirror uses; the other one gets letterboxed
  readonly property var mirrorFits: ["internal", "external"]

  property var cfg: pluginApi?.pluginSettings || ({})
  property var defaults: pluginApi?.manifest?.metadata?.defaultSettings || ({})

  // All connected outputs (including disabled ones), normalized
  property var displays: []
  readonly property var internalDisplay: displays.find(d => d.internal) || null
  readonly property var externalDisplays: displays.filter(d => !d.internal)
  readonly property var externalDisplay: externalDisplays.length > 0 ? externalDisplays[0] : null
  readonly property bool hasExternal: externalDisplay !== null
  readonly property bool hasProjector: externalDisplays.some(d => d.projector)

  // Manufacturers that only make projectors; others are caught by their EDID size
  readonly property var projectorMakes: /\b(epson|optoma|infocus|vivitek|christie|barco)\b/i

  // One of: "none", "internal", "mirror", "extend", "external"
  readonly property string currentMode: computeMode()
  // "internal" or "external" while mirroring, "" otherwise
  readonly property string currentMirrorFit: computeMirrorFit()

  // Fit used for the next mirror; follows the live state, starts at the configured default
  property string mirrorFit: configuredMirrorFit()
  onCurrentMirrorFitChanged: {
    if (currentMirrorFit)
      mirrorFit = currentMirrorFit;
  }

  // Hyprland >= 0.55 with a Lua config takes `hl.monitor()` via `hyprctl eval`,
  // older or hyprlang configs take `hyprctl keyword monitor`
  property bool useLua: false
  property bool busy: applyProcess.running

  // Last known enabled configuration of the internal display, used to restore it
  property var internalSnapshot: null

  property bool refreshPending: false

  // External output names from the last update, null until the first one so
  // displays that are already connected on startup are not treated as new
  property var knownExternals: null
  // Mode to apply for a newly connected display once hyprctl is idle
  property string pendingConnectMode: ""
  property bool hasNotifySend: false

  function isInternalName(name) {
    return /^(eDP|LVDS|DSI)-/.test(name || "");
  }

  // EDID reports a physical size of 0x0 for displays without a fixed size, which
  // in practice are projectors. Virtual outputs have no EDID (and no make) at all.
  function isProjector(monitor) {
    if (isInternalName(monitor.name) || !monitor.make)
      return false;
    if (projectorMakes.test(monitor.make))
      return true;
    if (/projector|beamer/i.test(monitor.model || ""))
      return true;
    return !monitor.physicalWidth && !monitor.physicalHeight;
  }

  function configuredMirrorFit() {
    if (hasProjector)
      return cfg.mirrorFitProjector ?? defaults.mirrorFitProjector ?? "external";
    return cfg.mirrorFit ?? defaults.mirrorFit ?? "internal";
  }

  function displayIcon(display) {
    if (!display || display.internal)
      return "device-laptop";
    return display.projector ? "device-projector" : "device-desktop";
  }

  // Resolutions are remembered per display (by its EDID description, which stays
  // the same across ports) and stored as Hyprland mode strings like "1920x1080@60.00"
  function resolutionId(display) {
    return display.description || display.name;
  }

  function formatRefresh(rate) {
    return String(Math.round(rate * 100) / 100);
  }

  function resolutionModes(display) {
    const result = [];
    for (const mode of display?.availableModes ?? []) {
      const match = /^(\d+)x(\d+)@([\d.]+)Hz$/.exec(mode);
      if (!match)
        continue;
      const key = match[1] + "x" + match[2] + "@" + match[3];
      if (result.some(m => m.key === key))
        continue;
      result.push({
        "key": key,
        "name": match[1] + "x" + match[2] + " @ " + formatRefresh(Number(match[3])) + " Hz"
      });
    }
    return result;
  }

  // The saved mode if the display still offers it, "preferred" otherwise
  function resolutionFor(display) {
    const saved = (cfg.resolutions ?? defaults.resolutions ?? {})[resolutionId(display)];
    if (saved && resolutionModes(display).some(m => m.key === saved))
      return saved;
    return "preferred";
  }

  function computeMode() {
    const ext = externalDisplay;
    const int = internalDisplay;
    if (!ext)
      return "none";
    if (!int)
      return ext.disabled ? "none" : "external";
    if (ext.disabled)
      return "internal";
    if (int.disabled)
      return "external";
    if (computeMirrorFit())
      return "mirror";
    return "extend";
  }

  function computeMirrorFit() {
    const ext = externalDisplay;
    const int = internalDisplay;
    if (!ext || !int || ext.disabled || int.disabled)
      return "";
    if (ext.mirrorOf === int.name)
      return "internal";
    if (int.mirrorOf === ext.name)
      return "external";
    return "";
  }

  function iconForMode(mode) {
    switch (mode) {
    case "mirror":
      return "copy";
    case "extend":
      return "layout-columns";
    case "external":
      return displayIcon(externalDisplay ?? {});
    default:
      return "device-laptop";
    }
  }

  function isModeAvailable(mode) {
    if (!isHyprland || !hasExternal)
      return false;
    if (mode === "external")
      return true;
    return internalDisplay !== null;
  }

  function normalize(monitor) {
    return {
      "id": monitor.id,
      "name": monitor.name || "",
      "description": monitor.description || "",
      "make": monitor.make || "",
      "model": monitor.model || "",
      "internal": isInternalName(monitor.name),
      "projector": isProjector(monitor),
      "disabled": !!monitor.disabled,
      "mirrorOf": (monitor.mirrorOf && monitor.mirrorOf !== "none") ? String(monitor.mirrorOf) : "",
      "width": monitor.width || 0,
      "height": monitor.height || 0,
      "refreshRate": monitor.refreshRate || 0,
      "scale": monitor.scale || 1,
      "x": monitor.x || 0,
      "y": monitor.y || 0,
      "availableModes": monitor.availableModes || []
    };
  }

  function updateDisplays(parsed) {
    const list = parsed.map(m => normalize(m));

    // `mirrorOf` is reported as a monitor id, resolve it to an output name
    for (const d of list) {
      if (d.mirrorOf) {
        const target = list.find(o => String(o.id) === d.mirrorOf);
        if (target)
          d.mirrorOf = target.name;
      }
    }

    const int = list.find(d => d.internal);
    if (int && !int.disabled && !int.mirrorOf) {
      internalSnapshot = {
        "mode": int.width + "x" + int.height + "@" + Number(int.refreshRate).toFixed(3),
        "position": int.x + "x" + int.y,
        "scale": int.scale
      };
    }

    displays = list;
    ensureVisibleOutput();

    const names = list.filter(d => !d.internal).map(d => d.name);
    const added = knownExternals === null ? [] : names.filter(n => !knownExternals.includes(n));
    knownExternals = names;
    if (added.length > 0)
      handleConnect(added);
  }

  function handleConnect(names) {
    const projector = names.some(name => displays.find(d => d.name === name)?.projector);
    let action = cfg.onConnect ?? defaults.onConnect ?? "none";
    if (projector) {
      const projectorAction = cfg.onConnectProjector ?? defaults.onConnectProjector ?? "default";
      if (projectorAction !== "default")
        action = projectorAction;
    }
    Logger.i("DisplayMode", "Connected:", names.join(", "), projector ? "(projector)" : "", "- on connect:", action);

    // A new display starts from the configured fit, not the last manual choice
    mirrorFit = configuredMirrorFit();

    if (action === "ask") {
      askForMode(names, projector);
    } else if (modes.includes(action)) {
      pendingConnectMode = action;
      applyConnectMode();
    }
  }

  function openPanel() {
    pluginApi?.withCurrentScreen(screen => {
      pluginApi.openPanel(screen);
    });
  }

  // Ask via a desktop notification with one action per mode; falls back to a
  // toast that opens the panel when notify-send is not available
  function askForMode(names, projector) {
    const label = names.map(name => {
      const display = displays.find(d => d.name === name);
      return display?.description || name;
    }).join(", ");
    const title = pluginApi?.tr(projector ? "notify.projector-title" : "notify.title");

    if (!hasNotifySend) {
      ToastService.showNotice(title, label, projector ? "device-projector" : "device-desktop", 8000, pluginApi?.tr("notify.choose"), () => openPanel());
      return;
    }
    if (askProcess.running)
      return;

    const icon = pluginApi?.pluginDir + "/icons/" + (projector ? "projector.svg" : "display.svg");
    const command = ["notify-send", "--wait", "--app-name=" + pluginApi?.tr("panel.title"), "--icon=" + icon];
    for (const mode of ["mirror", "extend", "external"]) {
      if (isModeAvailable(mode))
        command.push("--action=" + mode + "=" + pluginApi?.tr("mode." + mode));
    }
    // "default" is invoked when the notification body is clicked
    command.push("--action=default=" + pluginApi?.tr("notify.choose"), title, label);
    askProcess.command = command;
    askProcess.running = true;
  }

  function applyConnectMode() {
    const mode = pendingConnectMode;
    if (!mode || busy)
      return;
    pendingConnectMode = "";
    if (currentMode === mode && (mode !== "mirror" || currentMirrorFit === mirrorFit))
      return;
    if (setMode(mode))
      ToastService.showNotice(pluginApi?.tr("toast.connected"), pluginApi?.tr("mode." + mode), iconForMode(mode));
  }

  // Never leave the user without a picture, e.g. after unplugging in "external" mode
  function ensureVisibleOutput() {
    const int = internalDisplay;
    if (!int || !int.disabled || busy)
      return;
    if (externalDisplays.some(d => !d.disabled))
      return;
    Logger.w("DisplayMode", "No enabled output left, re-enabling", int.name);
    runRules([internalEnabledRule(int.name, "")]);
  }

  // ---------------------------------------------------------------------------
  // Rule building
  // ---------------------------------------------------------------------------

  function internalEnabledRule(name, mirror) {
    const snap = internalSnapshot;
    return {
      "output": name,
      "disabled": false,
      "mode": snap ? snap.mode : "preferred",
      "position": snap ? snap.position : "auto",
      "scale": snap ? snap.scale : "auto",
      "mirror": mirror
    };
  }

  function externalRule(display, mode, mirror) {
    if (mode === "internal")
      return {
        "output": display.name,
        "disabled": true
      };
    return {
      "output": display.name,
      "disabled": false,
      "mode": resolutionFor(display),
      "position": mode === "extend" ? "auto-right" : "auto",
      "scale": 1,
      "mirror": mirror
    };
  }

  function buildRules(mode, fit) {
    const int = internalDisplay;
    const primary = externalDisplay;
    const fitExternal = mode === "mirror" && fit === "external";
    const rules = [];

    // Restore the internal display first: it may be disabled, and an old mirror
    // must be cleared before the opposite direction is set (loops are rejected)
    if (int && mode !== "external" && !fitExternal && (int.disabled || int.mirrorOf))
      rules.push(internalEnabledRule(int.name, ""));

    // Enable the external displays before the internal one may get disabled
    for (const ext of externalDisplays) {
      let mirror = "";
      if (mode === "mirror" && !fitExternal)
        mirror = int.name;
      else if (fitExternal && ext.name !== primary.name)
        mirror = primary.name;
      rules.push(externalRule(ext, mode, mirror));
    }

    if (int && mode === "external") {
      rules.push({
        "output": int.name,
        "disabled": true
      });
    } else if (int && fitExternal) {
      rules.push(internalEnabledRule(int.name, primary.name));
    }
    return rules;
  }

  function luaString(value) {
    return "\"" + String(value).replace(/\\/g, "\\\\").replace(/"/g, "\\\"") + "\"";
  }

  function toLua(rule) {
    const parts = [];
    for (const key of ["output", "disabled", "mode", "position", "scale", "mirror"]) {
      if (!(key in rule))
        continue;
      const value = rule[key];
      parts.push(key + " = " + (typeof value === "string" ? luaString(value) : String(value)));
    }
    return "hl.monitor({ " + parts.join(", ") + " })";
  }

  function toKeyword(rule) {
    if (rule.disabled)
      return "keyword monitor " + rule.output + ",disable";
    let line = [rule.output, rule.mode, rule.position, rule.scale].join(",");
    if (rule.mirror)
      line += ",mirror," + rule.mirror;
    return "keyword monitor " + line;
  }

  function runRules(rules) {
    if (rules.length === 0)
      return;
    if (useLua)
      applyProcess.command = ["hyprctl", "eval", rules.map(r => toLua(r)).join("\n")];
    else
      applyProcess.command = ["hyprctl", "--batch", rules.map(r => toKeyword(r)).join(" ; ")];
    Logger.i("DisplayMode", "Applying:", JSON.stringify(applyProcess.command));
    applyProcess.running = true;
  }

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  function setMode(mode) {
    if (!modes.includes(mode)) {
      Logger.w("DisplayMode", "Unknown mode:", mode);
      return false;
    }
    if (!isModeAvailable(mode)) {
      Logger.w("DisplayMode", "Mode not available right now:", mode);
      return false;
    }
    if (busy)
      return false;
    runRules(buildRules(mode, mirrorFit));
    return true;
  }

  // Choose the mirror fit; re-applies immediately when already mirroring
  function setMirrorFit(fit) {
    if (!mirrorFits.includes(fit)) {
      Logger.w("DisplayMode", "Unknown mirror fit:", fit);
      return false;
    }
    mirrorFit = fit;
    if (currentMode !== "mirror" || currentMirrorFit === fit)
      return true;
    return setMode("mirror");
  }

  // Remember a resolution ("preferred" or a mode key) for an external display and
  // re-apply the current mode if the display is in use
  function setResolution(name, key) {
    const display = externalDisplays.find(d => d.name === name);
    if (!display || !pluginApi)
      return false;
    if (key !== "preferred" && !resolutionModes(display).some(m => m.key === key)) {
      Logger.w("DisplayMode", "Unknown resolution for", name + ":", key);
      return false;
    }
    if (busy)
      return false;

    const resolutions = Object.assign({}, cfg.resolutions ?? {});
    if (key === "preferred")
      delete resolutions[resolutionId(display)];
    else
      resolutions[resolutionId(display)] = key;
    pluginApi.pluginSettings.resolutions = resolutions;
    pluginApi.saveSettings();

    if (display.disabled)
      return true;
    runRules(buildRules(currentMode, currentMirrorFit || mirrorFit));
    return true;
  }

  function refresh() {
    if (!isHyprland)
      return;
    if (monitorsProcess.running) {
      refreshPending = true;
      return;
    }
    monitorsProcess.running = true;
  }

  // ---------------------------------------------------------------------------
  // Processes
  // ---------------------------------------------------------------------------

  Process {
    id: monitorsProcess
    command: ["hyprctl", "monitors", "all", "-j"]

    stdout: StdioCollector {
      onStreamFinished: {
        try {
          root.updateDisplays(JSON.parse(text || "[]"));
        } catch (e) {
          Logger.e("DisplayMode", "Failed to parse monitors:", e);
        }
      }
    }

    // QProcess::ExitStatus is not exposed to QML, so qmllint cannot resolve the signal signature
    onExited: exitCode => { // qmllint disable signal-handler-parameters
      if (exitCode !== 0)
        Logger.w("DisplayMode", "hyprctl monitors exited with code", exitCode);
      if (root.refreshPending) {
        root.refreshPending = false;
        root.refresh();
      }
    }
  }

  Process {
    id: applyProcess

    stdout: StdioCollector {
      onStreamFinished: {
        const out = text.trim();
        // hyprctl reports rule errors on stdout and still exits with 0
        if (out && out.split(/\s+/).some(word => word !== "ok")) {
          Logger.e("DisplayMode", "Applying display mode failed:", out);
          ToastService.showError(root.pluginApi?.tr("toast.apply-failed"), out);
        }
      }
    }

    onExited: exitCode => { // qmllint disable signal-handler-parameters
      if (exitCode !== 0)
        Logger.w("DisplayMode", "hyprctl exited with code", exitCode);
      // Mirroring changes do not emit a monitor event, so always re-read the state
      refreshDebounce.restart();
      Qt.callLater(root.applyConnectMode);
    }
  }

  Process {
    id: luaProbe
    command: ["hyprctl", "dispatch", "hl.dsp.no_op()"]

    stdout: StdioCollector {
      onStreamFinished: {
        root.useLua = text.trim() === "ok";
        Logger.i("DisplayMode", "Using", root.useLua ? "Lua (hyprctl eval)" : "legacy (hyprctl keyword)", "monitor rules");
      }
    }
  }

  Process {
    id: notifyProbe
    command: ["sh", "-c", "command -v notify-send"]

    onExited: exitCode => { // qmllint disable signal-handler-parameters
      root.hasNotifySend = exitCode === 0;
      if (!root.hasNotifySend)
        Logger.w("DisplayMode", "notify-send not found, asking via toast instead");
    }
  }

  Process {
    id: askProcess

    // notify-send --wait prints the invoked action, or nothing when dismissed
    stdout: StdioCollector {
      onStreamFinished: {
        const action = text.trim();
        if (action === "default")
          root.openPanel();
        else if (root.modes.includes(action))
          root.setMode(action);
      }
    }
  }

  // Hotplug and mode changes are delivered as Hyprland socket events
  Connections {
    target: root.isHyprland ? Hyprland : null
    function onRawEvent(event) {
      const events = ["monitoradded", "monitoraddedv2", "monitorremoved", "monitorremovedv2", "configreloaded"];
      if (events.includes(event.name))
        refreshDebounce.restart();
    }
  }

  Timer {
    id: refreshDebounce
    interval: 300
    onTriggered: root.refresh()
  }

  function init() {
    if (!isHyprland)
      return;
    luaProbe.running = true;
    notifyProbe.running = true;
    refresh();
  }

  Component.onCompleted: init()
  onIsHyprlandChanged: init()

  IpcHandler {
    target: "plugin:display-mode"

    function toggle() {
      if (root.pluginApi) {
        root.pluginApi.withCurrentScreen(screen => {
          root.pluginApi.togglePanel(screen);
        });
      }
    }

    function refresh() {
      root.refresh();
    }

    function set(mode: string): bool {
      return root.setMode(mode);
    }

    // Mirror using the resolution of "internal" or "external"
    function mirror(fit: string): bool {
      if (!root.mirrorFits.includes(fit))
        return false;
      root.mirrorFit = fit;
      return root.setMode("mirror");
    }

    // Set an external display's resolution, e.g. "1920x1080@60.00" or "preferred"
    function resolution(name: string, mode: string): bool {
      return root.setResolution(name, mode);
    }
  }
}
