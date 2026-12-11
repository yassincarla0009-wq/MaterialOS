// The month calendar in the clock's popup (KDE's, the one Plasma's own clock uses).
import QtQuick
import org.kde.plasma.workspace.calendar as PlasmaCalendar

PlasmaCalendar.MonthView {
    today: root.now
    showWeekNumbers: false
}
