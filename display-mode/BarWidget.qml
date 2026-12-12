import Quickshell
import qs.Commons
import qs.Services.UI
import qs.Widgets

NIconButton {
  id: root

  property var pluginApi: null

  property ShellScreen screen
  property string widgetId: ""
  property string section: ""
  property int sectionWidgetIndex: -1
  property int sectionWidgetsCount: 0

  property var cfg: pluginApi?.pluginSettings || ({})
  property var defaults: pluginApi?.manifest?.metadata?.defaultSettings || ({})

  readonly property string iconColorKey: cfg.iconColor ?? defaults.iconColor
  readonly property var mainInstance: pluginApi?.mainInstance
  readonly property string mode: mainInstance?.currentMode ?? "none"
  readonly property bool hideWithoutExternal: cfg.hideWithoutExternal ?? defaults.hideWithoutExternal ?? true
  readonly property bool shouldShow: !hideWithoutExternal || (mainInstance?.hasExternal ?? false)

  // The bar loader drops layout space for widgets with zero opacity
  visible: shouldShow
  opacity: shouldShow ? 1.0 : 0.0

  icon: {
    switch (mode) {
    case "mirror":
      return "copy";
    case "extend":
      return "layout-columns";
    case "external":
      return "device-desktop";
    default:
      return "device-laptop";
    }
  }
  tooltipText: pluginApi?.tr("widget.tooltip", {
    "mode": pluginApi?.tr("mode." + mode)
  })
  tooltipDirection: BarService.getTooltipDirection(screen?.name)
  baseSize: Style.getCapsuleHeightForScreen(screen?.name)
  applyUiScale: false
  customRadius: Style.radiusL
  colorBg: Style.capsuleColor
  colorFg: Color.resolveColorKey(iconColorKey)

  border.color: Style.capsuleBorderColor
  border.width: Style.capsuleBorderWidth

  onClicked: {
    if (pluginApi)
      pluginApi.togglePanel(root.screen, this);
  }

  onRightClicked: PanelService.showContextMenu(contextMenu, root, screen)

  NPopupContextMenu {
    id: contextMenu

    model: [
      {
        "label": pluginApi?.tr("menu.settings"),
        "action": "settings",
        "icon": "settings"
      }
    ]

    onTriggered: action => {
      contextMenu.close();
      PanelService.closeContextMenu(screen);
      if (action === "settings")
        BarService.openPluginSettings(root.screen, pluginApi.manifest);
    }
  }
}
