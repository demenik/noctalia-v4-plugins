import QtQuick
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.Services.Compositor

Item {
  id: root

  property var pluginApi: null

  readonly property bool isHyprland: CompositorService.isHyprland

  // All connected outputs (including disabled ones), normalized
  property var displays: []
  readonly property var internalDisplay: displays.find(d => d.internal) || null
  readonly property var externalDisplays: displays.filter(d => !d.internal)
  readonly property var externalDisplay: externalDisplays.length > 0 ? externalDisplays[0] : null
  readonly property bool hasExternal: externalDisplay !== null

  // One of: "none", "internal", "mirror", "extend", "external"
  readonly property string currentMode: computeMode()

  function isInternalName(name) {
    return /^(eDP|LVDS|DSI)-/.test(name || "");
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
    if (ext.mirrorOf === int.name)
      return "mirror";
    return "extend";
  }

  function normalize(monitor) {
    return {
      "name": monitor.name || "",
      "description": monitor.description || "",
      "internal": isInternalName(monitor.name),
      "disabled": !!monitor.disabled,
      "mirrorOf": (monitor.mirrorOf && monitor.mirrorOf !== "none") ? monitor.mirrorOf : "",
      "width": monitor.width || 0,
      "height": monitor.height || 0,
      "refreshRate": monitor.refreshRate || 0,
      "scale": monitor.scale || 1,
      "x": monitor.x || 0,
      "y": monitor.y || 0,
      "availableModes": monitor.availableModes || []
    };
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

  property bool refreshPending: false

  Process {
    id: monitorsProcess
    command: ["hyprctl", "monitors", "all", "-j"]

    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const parsed = JSON.parse(text || "[]");
          root.displays = parsed.map(m => root.normalize(m));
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

  Component.onCompleted: refresh()
  onIsHyprlandChanged: refresh()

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
  }
}
