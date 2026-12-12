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
  readonly property string currentMode: mainInstance?.currentMode ?? "none"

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

      // -----------------------------------------------------------------------
      // Header
      // -----------------------------------------------------------------------

      NBox {
        Layout.fillWidth: true
        Layout.preferredHeight: headerLayout.implicitHeight + Style.margin2M

        RowLayout {
          id: headerLayout
          anchors {
            fill: parent
            margins: Style.marginM
          }
          spacing: Style.marginM

          NIcon {
            icon: mainInstance?.iconForMode(root.currentMode) ?? "device-laptop"
            pointSize: Style.fontSizeXXL
            color: Color.mPrimary
          }

          ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            NText {
              Layout.fillWidth: true
              text: pluginApi?.tr("panel.title")
              pointSize: Style.fontSizeL
              font.weight: Style.fontWeightBold
              color: Color.mOnSurface
            }

            NText {
              Layout.fillWidth: true
              elide: Text.ElideRight
              text: pluginApi?.tr("mode." + root.currentMode)
              pointSize: Style.fontSizeXS
              color: Color.mOnSurfaceVariant
            }
          }

          NIconButton {
            icon: "refresh"
            tooltipText: pluginApi?.tr("panel.refresh")
            baseSize: Style.baseWidgetSize * 0.8
            enabled: mainInstance?.isHyprland ?? false
            onClicked: mainInstance?.refresh()
          }

          NIconButton {
            icon: "close"
            tooltipText: pluginApi?.tr("panel.close")
            baseSize: Style.baseWidgetSize * 0.8
            onClicked: pluginApi?.closePanel(pluginApi.panelOpenScreen)
          }
        }
      }

      NBox {
        visible: !(mainInstance?.isHyprland ?? false)
        Layout.fillWidth: true
        Layout.preferredHeight: unsupportedText.implicitHeight + Style.margin2M

        NText {
          id: unsupportedText
          anchors {
            fill: parent
            margins: Style.marginM
          }
          wrapMode: Text.WordWrap
          text: pluginApi?.tr("panel.unsupported")
          color: Color.mError
        }
      }

      // -----------------------------------------------------------------------
      // Mode selection
      // -----------------------------------------------------------------------

      NBox {
        Layout.fillWidth: true
        Layout.preferredHeight: modeLayout.implicitHeight + Style.margin2M

        ColumnLayout {
          id: modeLayout
          anchors {
            fill: parent
            margins: Style.marginM
          }
          spacing: Style.marginS

          NLabel {
            Layout.fillWidth: true
            Layout.leftMargin: Style.marginXS
            label: pluginApi?.tr("panel.mode")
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

                readonly property bool active: root.currentMode === modelData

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

          NLabel {
            visible: root.currentMode === "mirror"
            Layout.fillWidth: true
            Layout.topMargin: Style.marginS
            Layout.leftMargin: Style.marginXS
            label: pluginApi?.tr("panel.fit")
            description: pluginApi?.tr("panel.fit-desc")
          }

          RowLayout {
            visible: root.currentMode === "mirror"
            Layout.fillWidth: true
            spacing: Style.marginS

            Repeater {
              model: mainInstance?.mirrorFits ?? []

              delegate: NButton {
                required property string modelData

                readonly property bool active: (mainInstance?.currentMirrorFit ?? "") === modelData

                Layout.fillWidth: true
                text: pluginApi?.tr("fit." + modelData)
                icon: modelData === "internal" ? "device-laptop" : (mainInstance?.displayIcon(mainInstance?.externalDisplay) ?? "device-desktop")
                outlined: !active
                enabled: !(mainInstance?.busy ?? true)
                onClicked: {
                  if (!active)
                    mainInstance?.setMirrorFit(modelData);
                }
              }
            }
          }
        }
      }

      // -----------------------------------------------------------------------
      // Connected displays
      // -----------------------------------------------------------------------

      NBox {
        visible: root.displays.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: displaysLayout.implicitHeight + Style.margin2M

        ColumnLayout {
          id: displaysLayout
          anchors {
            fill: parent
            margins: Style.marginM
          }
          spacing: Style.marginS

          NLabel {
            Layout.fillWidth: true
            Layout.leftMargin: Style.marginXS
            label: pluginApi?.tr("panel.displays")
          }

          Repeater {
            model: root.displays

            delegate: NBox {
              required property var modelData

              readonly property var resolutions: modelData.internal ? [] : (mainInstance?.resolutionModes(modelData) ?? [])

              Layout.fillWidth: true
              Layout.preferredHeight: cardLayout.implicitHeight + Style.margin2M
              color: Color.mSurface
              forceOpaque: true

              ColumnLayout {
                id: cardLayout
                anchors {
                  fill: parent
                  margins: Style.marginM
                }
                spacing: Style.marginS

                RowLayout {
                  Layout.fillWidth: true
                  spacing: Style.marginM
                  opacity: modelData.disabled ? 0.65 : 1.0

                  NIcon {
                    icon: mainInstance?.displayIcon(modelData) ?? "device-desktop"
                    pointSize: Style.fontSizeXXL
                    color: modelData.disabled ? Color.mOnSurfaceVariant : Color.mPrimary
                  }

                  ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    NText {
                      Layout.fillWidth: true
                      elide: Text.ElideRight
                      text: modelData.description || modelData.name
                      font.weight: Style.fontWeightMedium
                      color: Color.mOnSurface
                    }

                    NText {
                      Layout.fillWidth: true
                      elide: Text.ElideRight
                      text: modelData.projector ? pluginApi?.tr("panel.projector", {
                        "name": modelData.name
                      }) : modelData.name
                      pointSize: Style.fontSizeXS
                      color: Color.mOnSurfaceVariant
                    }
                  }

                  NText {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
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

                RowLayout {
                  visible: resolutions.length > 0
                  Layout.fillWidth: true
                  spacing: Style.marginM

                  NText {
                    Layout.fillWidth: true
                    text: pluginApi?.tr("panel.resolution")
                    pointSize: Style.fontSizeS
                    color: Color.mOnSurfaceVariant
                  }

                  NComboBox {
                    minimumWidth: 180
                    model: [
                      {
                        "key": "preferred",
                        "name": pluginApi?.tr("panel.resolution-auto")
                      }
                    ].concat(resolutions)
                    currentKey: mainInstance?.resolutionFor(modelData) ?? "preferred"
                    enabled: !(mainInstance?.busy ?? true)
                    onSelected: key => mainInstance?.setResolution(modelData.name, key)
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
