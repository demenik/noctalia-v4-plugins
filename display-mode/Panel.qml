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

      GridLayout {
        Layout.fillWidth: true
        columns: 2
        rowSpacing: Style.marginS
        columnSpacing: Style.marginS

        Repeater {
          model: mainInstance?.modes ?? []

          delegate: NButton {
            required property string modelData

            readonly property bool active: (mainInstance?.currentMode ?? "") === modelData

            Layout.fillWidth: true
            text: pluginApi?.tr("mode." + modelData)
            icon: mainInstance?.iconForMode(modelData) ?? ""
            outlined: !active
            enabled: !(mainInstance?.busy ?? true) && (mainInstance?.isModeAvailable(modelData) ?? false)
            onClicked: {
              if (!active)
                mainInstance?.setMode(modelData);
            }
          }
        }
      }

      RowLayout {
        Layout.fillWidth: true
        visible: (mainInstance?.currentMode ?? "") === "mirror"
        spacing: Style.marginS

        NText {
          text: pluginApi?.tr("panel.fit")
          color: Color.mOnSurfaceVariant
        }

        Repeater {
          model: mainInstance?.mirrorFits ?? []

          delegate: NButton {
            required property string modelData

            readonly property bool active: (mainInstance?.currentMirrorFit ?? "") === modelData

            Layout.fillWidth: true
            text: pluginApi?.tr("fit." + modelData)
            icon: modelData === "internal" ? "device-laptop" : "device-desktop"
            outlined: !active
            enabled: !(mainInstance?.busy ?? true)
            onClicked: {
              if (!active)
                mainInstance?.setMirrorFit(modelData);
            }
          }
        }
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
