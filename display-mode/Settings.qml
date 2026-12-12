import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Widgets

ColumnLayout {
  id: root

  property var pluginApi: null

  property var cfg: pluginApi?.pluginSettings || ({})
  property var defaults: pluginApi?.manifest?.metadata?.defaultSettings || ({})

  property bool valueHideWithoutExternal: cfg.hideWithoutExternal ?? defaults.hideWithoutExternal ?? true
  property string valueActiveColor: cfg.activeColor ?? defaults.activeColor ?? "primary"
  property string valueInactiveColor: cfg.inactiveColor ?? defaults.inactiveColor ?? "none"
  property string valueMirrorFit: cfg.mirrorFit ?? defaults.mirrorFit ?? "internal"
  property string valueOnConnect: cfg.onConnect ?? defaults.onConnect ?? "none"
  property string valueMirrorFitProjector: cfg.mirrorFitProjector ?? defaults.mirrorFitProjector ?? "external"
  property string valueOnConnectProjector: cfg.onConnectProjector ?? defaults.onConnectProjector ?? "default"

  readonly property var fitModel: ["internal", "external"].map(key => ({
    "key": key,
    "name": pluginApi?.tr("fit." + key)
  }))

  function onConnectModel(keys) {
    return keys.map(key => ({
      "key": key,
      "name": pluginApi?.tr(["default", "none", "ask"].includes(key) ? "onConnect." + key : "mode." + key)
    }));
  }

  spacing: Style.marginL

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.onConnect.label")
    description: pluginApi?.tr("settings.onConnect.desc")
    model: root.onConnectModel(["none", "ask", "mirror", "extend", "external"])
    currentKey: root.valueOnConnect
    onSelected: key => root.valueOnConnect = key
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.mirrorFit.label")
    description: pluginApi?.tr("settings.mirrorFit.desc")
    model: root.fitModel
    currentKey: root.valueMirrorFit
    onSelected: key => root.valueMirrorFit = key
  }

  NDivider {
    Layout.fillWidth: true
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.onConnectProjector.label")
    description: pluginApi?.tr("settings.onConnectProjector.desc")
    model: root.onConnectModel(["default", "none", "ask", "mirror", "extend", "external"])
    currentKey: root.valueOnConnectProjector
    onSelected: key => root.valueOnConnectProjector = key
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.mirrorFitProjector.label")
    description: pluginApi?.tr("settings.mirrorFitProjector.desc")
    model: root.fitModel
    currentKey: root.valueMirrorFitProjector
    onSelected: key => root.valueMirrorFitProjector = key
  }

  NDivider {
    Layout.fillWidth: true
  }

  NToggle {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.hideWithoutExternal.label")
    description: pluginApi?.tr("settings.hideWithoutExternal.desc")
    checked: root.valueHideWithoutExternal
    onToggled: checked => root.valueHideWithoutExternal = checked
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.activeColor.label")
    description: pluginApi?.tr("settings.activeColor.desc")
    model: Color.colorKeyModel
    currentKey: root.valueActiveColor
    onSelected: key => root.valueActiveColor = key
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.inactiveColor.label")
    description: pluginApi?.tr("settings.inactiveColor.desc")
    model: Color.colorKeyModel
    currentKey: root.valueInactiveColor
    onSelected: key => root.valueInactiveColor = key
  }

  function saveSettings() {
    if (!pluginApi)
      return;
    pluginApi.pluginSettings.hideWithoutExternal = root.valueHideWithoutExternal;
    pluginApi.pluginSettings.activeColor = root.valueActiveColor;
    pluginApi.pluginSettings.inactiveColor = root.valueInactiveColor;
    pluginApi.pluginSettings.mirrorFit = root.valueMirrorFit;
    pluginApi.pluginSettings.onConnect = root.valueOnConnect;
    pluginApi.pluginSettings.mirrorFitProjector = root.valueMirrorFitProjector;
    pluginApi.pluginSettings.onConnectProjector = root.valueOnConnectProjector;
    pluginApi.saveSettings();
  }
}
