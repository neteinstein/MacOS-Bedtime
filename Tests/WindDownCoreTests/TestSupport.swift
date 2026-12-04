import WindDownCore
import Foundation

/// A Gregorian calendar in Lisbon, with the week starting on Monday, so tests don't depend on
/// the machine's settings. Lisbon has daylight saving time, for the tests that need it.
let lisbon: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Lisbon")!
    calendar.firstWeekday = 2
    calendar.locale = Locale(identifier: "en_GB")
    return calendar
}()

/// A local time in Lisbon on any day.
func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    lisbon.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

/// A local time in Lisbon in November 2026. 23 November 2026 is a Monday.
func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    date(2026, 11, day, hour, minute)
}

func time(_ hour: Int, _ minute: Int = 0) -> TimeOfDay { TimeOfDay(hour: hour, minute: minute) }

/// A rule that does only what each test turns on.
func bare(_ name: String = "Rule", days: Set<Weekday> = Set(Weekday.allCases), start: TimeOfDay = time(22, 30),
          end: TimeOfDay = time(7), fadeIn: Int = 0, fadeOut: Int = 0) -> Rule {
    Rule(name: name, days: days, start: start, end: end, fadeInMinutes: fadeIn, fadeOutMinutes: fadeOut,
         mutesSound: false, dimsScreen: false, warmsScreen: false, remindsToWindDown: false)
}
