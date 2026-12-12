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
  property string valueIconColor: cfg.iconColor ?? defaults.iconColor ?? "none"

  spacing: Style.marginL

  NToggle {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.hideWithoutExternal.label")
    description: pluginApi?.tr("settings.hideWithoutExternal.desc")
    checked: root.valueHideWithoutExternal
    onToggled: checked => root.valueHideWithoutExternal = checked
  }

  NComboBox {
    Layout.fillWidth: true
    label: pluginApi?.tr("settings.iconColor.label")
    description: pluginApi?.tr("settings.iconColor.desc")
    model: Color.colorKeyModel
    currentKey: root.valueIconColor
    onSelected: key => root.valueIconColor = key
  }

  function saveSettings() {
    if (!pluginApi)
      return;
    pluginApi.pluginSettings.hideWithoutExternal = root.valueHideWithoutExternal;
    pluginApi.pluginSettings.iconColor = root.valueIconColor;
    pluginApi.saveSettings();
  }
}
