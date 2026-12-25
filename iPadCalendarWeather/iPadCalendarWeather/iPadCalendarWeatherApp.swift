import SwiftUI
import UserNotifications

@main
struct iPadCalendarWeatherApp: App {
    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        AlarmRinger.shared.setup()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
