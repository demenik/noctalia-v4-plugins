import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Widgets

Item {
  id: root

  property var pluginApi: null

  readonly property var geometryPlaceholder: panelContainer
  readonly property bool allowAttach: true

  property real contentPreferredWidth: 380 * Style.uiScaleRatio
  property real contentPreferredHeight: content.implicitHeight + Style.marginL * 2

  readonly property var mainInstance: pluginApi?.mainInstance
  readonly property var displays: mainInstance?.displays ?? []

  anchors.fill: parent

  Component.onCompleted: mainInstance?.refresh()

  Rectangle {
    id: panelContainer
    anchors.fill: parent
    color: "transparent"

    ColumnLayout {
      id: content
      anchors {
        left: parent.left
        right: parent.right
        top: parent.top
        margins: Style.marginL
      }
      spacing: Style.marginM

      NText {
        text: pluginApi?.tr("panel.title")
        pointSize: Style.fontSizeL
        font.weight: Style.fontWeightBold
        color: Color.mOnSurface
      }

      NText {
        visible: !(mainInstance?.isHyprland ?? false)
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: pluginApi?.tr("panel.unsupported")
        color: Color.mError
      }

      NText {
        text: pluginApi?.tr("panel.current", {
          "mode": pluginApi?.tr("mode." + (mainInstance?.currentMode ?? "none"))
        })
        color: Color.mOnSurfaceVariant
      }

      Repeater {
        model: root.displays

        delegate: NBox {
          required property var modelData

          Layout.fillWidth: true
          Layout.preferredHeight: row.implicitHeight + Style.marginM * 2

          RowLayout {
            id: row
            anchors.fill: parent
            anchors.margins: Style.marginM
            spacing: Style.marginM

            NIcon {
              icon: modelData.internal ? "device-laptop" : "device-desktop"
              pointSize: Style.fontSizeXL
              color: modelData.disabled ? Color.mOnSurfaceVariant : Color.mPrimary
            }

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 0

              NText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: modelData.name + (modelData.description ? "  " + modelData.description : "")
                color: Color.mOnSurface
              }

              NText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                pointSize: Style.fontSizeS
                color: Color.mOnSurfaceVariant
                text: {
                  if (modelData.disabled)
                    return pluginApi?.tr("panel.disabled");
                  if (modelData.mirrorOf)
                    return pluginApi?.tr("panel.mirroring", {
                      "target": modelData.mirrorOf
                    });
                  return modelData.width + "x" + modelData.height + " @ " + Math.round(modelData.refreshRate) + " Hz";
                }
              }
            }
          }
        }
      }
    }
  }
}
