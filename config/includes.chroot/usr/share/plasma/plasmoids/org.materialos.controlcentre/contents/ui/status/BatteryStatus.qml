// Keeps root.batteryPercent / charging / batteryIcon in sync (stays -1 on desktops without a battery).
import QtQuick
import org.kde.plasma.private.battery

Item {
    BatteryControlModel { id: battery }
    readonly property bool isCharging: battery.pluggedIn && battery.state === BatteryControlModel.Charging
    readonly property int level: battery.percent
    Binding { target: root; property: "batteryPercent"; value: battery.hasInternalBatteries ? level : -1 }
    Binding { target: root; property: "charging"; value: isCharging }
    Binding {
        target: root; property: "batteryIcon"
        value: "battery-" + String(Math.round(level / 10) * 10).padStart(3, "0") + (isCharging ? "-charging" : "")
    }
}
