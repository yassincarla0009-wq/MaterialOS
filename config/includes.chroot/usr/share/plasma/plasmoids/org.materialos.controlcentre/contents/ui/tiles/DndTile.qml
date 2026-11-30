import QtQuick
import org.kde.notificationmanager as NotificationManager
import ".."

Tile {
    id: tile
    NotificationManager.Settings { id: settings }
    property date tick: new Date()
    Timer { interval: 15000; running: true; repeat: true; onTriggered: tile.tick = new Date() }
    active: {
        tile.tick
        const until = settings.notificationsInhibitedUntil
        return !!until && !isNaN(until.getTime()) && Date.now() < until.getTime()
    }
    iconName: active ? "notifications-disabled" : "notifications"
    title: "Do not disturb"
    subtitle: active ? "On" : "Off"
    onActivated: {
        if (active) {
            settings.notificationsInhibitedUntil = undefined
            settings.revokeApplicationInhibitions()
        } else {
            const d = new Date()
            d.setFullYear(d.getFullYear() + 1)      // "until turned off", like Plasma does
            settings.notificationsInhibitedUntil = d
        }
        settings.save()
        tile.tick = new Date()
    }
    onOpenSettings: root.openSettings("notifications")
}
