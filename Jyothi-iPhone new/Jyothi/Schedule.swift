import Foundation

enum Campus {
    static let zone = TimeZone(identifier: "Asia/Kolkata")!
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "en_IN")
        c.timeZone = zone
        c.firstWeekday = 2
        return c
    }()

    static func form(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = calendar
        f.timeZone = zone
        f.dateFormat = pattern
        return f.string(from: date).replacingOccurrences(of: "\u{202F}", with: " ")
    }

    static func time(_ date: Date) -> String { form(date, "h:mm a") }
    static func midnight(_ date: Date) -> Date { calendar.startOfDay(for: date) }
    static func day(_ date: Date, plus n: Int) -> Date {
        calendar.date(byAdding: .day, value: n, to: midnight(date))!
    }
    static func weekday(_ date: Date) -> Int { (calendar.component(.weekday, from: date) + 5) % 7 }
    static func date(_ iso: String) -> Date {
        let bits = iso.split(separator: "-").compactMap { Int($0) }
        return calendar.date(from: DateComponents(year: bits[0], month: bits[1], day: bits[2]))!
    }
    static func at(_ day: Date, _ hhmm: String) -> Date {
        let pair = hhmm.split(separator: ":").compactMap { Int($0) }
        return midnight(day).addingTimeInterval(Double(pair[0] * 60 + pair[1]) * 60)
    }
    static func relative(_ date: Date, to now: Date) -> String {
        if midnight(date) == midnight(now) { return "Today" }
        if midnight(date) == day(now, plus: 1) { return "Tomorrow" }
        return form(date, "EEEE")
    }
    static func left(_ start: Date, _ end: Date) -> Int {
        max(0, Int(ceil(end.timeIntervalSince(start) / 60)))
    }
    static func duration(_ minutes: Int) -> String {
        if minutes >= 1440 {
            let hours = (minutes % 1440) / 60
            return "\(minutes / 1440)d" + (hours > 0 ? " \(hours)h" : "")
        }
        if minutes >= 60 {
            return "\(minutes / 60)h" + (minutes % 60 > 0 ? " \(minutes % 60)m" : "")
        }
        return "\(minutes) min"
    }
}

struct Preferences: Codable, Equatable {
    var mondayLab = "lab"
    var tuesdayLab = "lab"
    var elective = "choice"
    var enabled = false
    var warnings = true
    var changes = true
    var weekly = false
    var sound = true

    var usesWeekly: Bool { weekly || !warnings || !changes }
    var hasAlerts: Bool { enabled && (warnings || changes) }
}

struct Subject: Codable {
    let title: String
    let full: String?
    let code: String
    let teacher: String
    let tag: String
    let icon: String
    let color: Int
    let keywords: [String]
    var name: String { full ?? title }
}

struct Period: Identifiable {
    let start: Date
    var end: Date
    let number: Int
    var last: Int
    let key: String
    let subject: Subject
    let suffix: String
    var id: String { "\(Int(start.timeIntervalSince1970))-\(key)" }
    var isBreak: Bool { number == 0 }
    var hours: String { number == last ? "\(number)" : "\(number)–\(last)" }
    var label: String { isBreak ? subject.code : "Period \(hours)" }
    var title: String { subject.title + suffix }
    var time: String { "\(Campus.time(start)) – \(Campus.time(end))" }
    var length: Int { Campus.left(start, end) }
    func live(_ now: Date) -> Bool { start <= now && now < end }
    func progress(at now: Date) -> Double {
        min(1, max(0, now.timeIntervalSince(start) / end.timeIntervalSince(start)))
    }
    var summary: String {
        if isBreak { return "\(title) · \(time)" }
        return "\(label) · \(title)\n\(time) · \(subject.teacher)"
    }
}

struct DayState {
    let current: Period?
    let next: Period
    let upcoming: [Period]
    var focus: Period { current ?? next }
}

struct Schedule: Decodable {
    let college: String
    let section: String
    let room: String
    let effective: String
    let regular: [String]
    let friday: [String]
    let week: [[String]]
    let subjects: [String: Subject]

    static func read(_ url: URL) throws -> Schedule {
        let s = try JSONDecoder().decode(Schedule.self, from: Data(contentsOf: url))
        guard s.week.count == 5, s.week.allSatisfy({ $0.count == 7 }),
              s.regular.count == 7, s.friday.count == 7 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return s
    }
    static let shared = try! read(Bundle.main.url(forResource: "Timetable", withExtension: "json")!)
    var firstDay: Date { Campus.date(effective) }

    func entries(on day: Date, _ p: Preferences, breaks: Bool = true, grouped: Bool = false) -> [Period] {
        let index = Campus.weekday(day)
        guard index < 5, Campus.midnight(day) >= firstDay else { return [] }
        let clock = index == 4 ? friday : regular
        var result = [Period]()
        for (i, cell) in week[index].enumerated() {
            let times = clock[i].components(separatedBy: "-")
            let start = Campus.at(day, times[0])
            let end = Campus.at(day, times[1])
            var key = cell
            var suffix = ""
            if cell == "lab" { key = index == 0 ? p.mondayLab : p.tuesdayLab }
            if cell == "choice" { key = p.elective }
            if cell.hasSuffix("T") || cell.hasSuffix("R") {
                key = String(cell.dropLast())
                suffix = " (\(cell.suffix(1)))"
            }
            if let previous = result.last {
                if grouped && previous.key == key && previous.suffix == suffix {
                    let j = result.count - 1
                    result[j].end = end
                    result[j].last = i + 1
                    continue
                }
                if breaks && start > previous.end {
                    let gap = i == 4 ? "lunch" : "break"
                    result.append(Period(start: previous.end, end: start, number: 0, last: 0,
                                         key: gap, subject: subjects[gap]!, suffix: ""))
                }
            }
            let info = subjects[key] ?? subjects[cell]!
            result.append(Period(start: start, end: end, number: i + 1, last: i + 1,
                                 key: key, subject: info, suffix: suffix))
        }
        return result
    }

    func state(at now: Date, _ p: Preferences) -> DayState {
        let day = max(firstDay, Campus.midnight(now))
        let rows = entries(on: day, p)
        let current = rows.first { $0.live(now) }
        let later = rows.filter { $0.start > now }
        if let next = later.first(where: { !$0.isBreak }) {
            return DayState(current: current, next: next, upcoming: later)
        }
        for n in 1...7 {
            let following = entries(on: Campus.day(day, plus: n), p)
            if let next = following.first {
                return DayState(current: current, next: next, upcoming: following)
            }
        }
        preconditionFailure("Timetable must have at least one teaching day.")
    }
}

struct Reminder: Equatable {
    let id: String
    let when: Date
    let title: String
    let body: String
    let weekly: Bool
    var components: DateComponents {
        let fields: Set<Calendar.Component> = weekly
            ? [.weekday, .hour, .minute, .second] : [.year, .month, .day, .hour, .minute, .second]
        var parts = Campus.calendar.dateComponents(fields, from: when)
        parts.timeZone = Campus.zone
        parts.calendar = Campus.calendar
        return parts
    }
}

extension Schedule {
    func reminders(after now: Date, _ p: Preferences) -> [Reminder] {
        guard p.hasAlerts else { return [] }
        var result = [Reminder]()
        let start = max(Campus.midnight(now), firstDay)
        let weekly = p.usesWeekly && now >= firstDay
        for offset in 0..<(weekly ? 7 : 14) {
            let day = Campus.day(start, plus: offset)
            let rows = entries(on: day, p, breaks: false, grouped: p.weekly)
            for (i, row) in rows.enumerated() {
                func append(_ date: Date, _ type: String, _ title: String, _ body: String) {
                    guard weekly || date > now else { return }
                    let anchor = weekly ? "w\(Campus.weekday(day))" : "d\(Int(day.timeIntervalSince1970))"
                    result.append(Reminder(id: "jec.\(anchor).\(row.number).\(type)",
                                           when: date, title: title, body: body, weekly: weekly))
                }
                if p.warnings {
                    append(row.end.addingTimeInterval(-300), "early", "5 minutes left · \(row.label)",
                           "\(row.title) ends at \(Campus.time(row.end)).")
                }
                if p.changes {
                    if i + 1 < rows.count {
                        let next = rows[i + 1]
                        let gap = Campus.left(row.end, next.start)
                        let prefix = gap == 0 ? "" : (row.last == 4 ? "Lunch · " : "\(gap) min break · ")
                        append(row.end, "end", "\(prefix)Next · \(next.title)",
                               "\(next.label) at \(Campus.time(next.start)) · \(next.subject.teacher)")
                    } else {
                        let next = state(at: row.end, p).next
                        append(row.end, "end", "Classes finished for today",
                               "Next · \(Campus.form(next.start, "EEE")) \(Campus.time(next.start)) · \(next.title) · \(next.subject.teacher)")
                    }
                }
                if !weekly && result.count >= 62 { return Array(result.prefix(62)) }
            }
        }
        return result
    }
}
