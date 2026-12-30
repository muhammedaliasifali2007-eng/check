import Foundation

/// Local answers are always computed from the same timetable and selections as Today.
struct Assistant {
    let table: Schedule
    let prefs: Preferences

    func reply(to message: String, at now: Date) -> String {
        let line = message.lowercased()
        let words = line.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        let normalized = " " + words.joined(separator: " ") + " "
        func has(_ phrase: String) -> Bool { normalized.contains(" \(phrase) ") }
        func any(_ terms: [String]) -> Bool { terms.contains(where: has) }
        let mood = table.state(at: now, prefs)
        let explicit = targetDay(words, now)
        let date = explicit ?? now
        let day = Campus.form(date, "EEEE")
        let rows = table.entries(on: date, prefs)
        let lessons = rows.filter { !$0.isBreak }
        let isNext = any(["next", "after this", "upcoming", "coming up", "afterwards"])
        let isCurrent = any(["now", "current", "left", "remaining", "right now", "going on", "this period", "this class",
                             "what period is it", "which period is it", "what hour is it", "what class are we in"])
        let teachers = any(["teacher", "teachers", "who", "faculty", "professor", "teaches", "taking", "sir", "miss"])
        let noClass = "No classes on \(day). The timetable runs Monday to Friday."
        func describe(_ period: Period) -> String {
            let prefix = Campus.form(period.start, "EEE d MMM") + " · "
            return prefix + period.summary
        }
        if any(["alerts", "alert", "notification", "notifications", "reminders", "remind", "alarms"]) {
            return "Tap the bell on Today to set five-minute warnings and next-period alerts, check permission or send a test."
        }
        if any(["room", "where", "classroom", "location"]) {
            return "\(table.section) is assigned to \(table.room). The sheet doesn’t list separate lab rooms."
        }
        if any(["time now", "current time", "what time is it", "clock"]) {
            return "It’s \(Campus.form(now, "h:mm a, EEEE d MMMM")) in Kerala (IST)."
        }
        if explicit != nil && rows.isEmpty { return noClass }
        if has("how many") && any(["periods","classes","hours"]) {
            let left = any(["left","remaining","more"])
            let count = left ? lessons.filter { $0.end > now }.count : lessons.count
            let text = count == 1 ? "period" : "periods"
            return "\(day) · \(count) \(text)" + (left ? " left, including any class in progress." : " on the timetable.")
        }
        if let n = requestedPeriod(words) {
            if let row = lessons.first(where: { $0.number == n }) { return describe(row) }
            return lessons.isEmpty ? noClass : "There are seven periods. Try “Period 3 on Thursday”."
        }
        if let time = requestedTime(line, on: date) {
            if let row = rows.first(where: { $0.live(time) }) { return describe(row) }
            return "No class at \(Campus.time(time)) on \(day)."
        }
        if any(["lunch", "food", "break", "breaks", "recess", "interval"]) {
            let lunch = any(["lunch", "food"])
            let gaps = rows.filter { $0.isBreak && (!lunch || $0.key == "lunch") }
            if gaps.isEmpty { return noClass }
            if isNext && explicit == nil {
                if let gap = gaps.first(where: { $0.start > now }) {
                    return "\(gap.summary)\nStarts in \(Campus.duration(Campus.left(now, gap.start)))."
                }
                let nextDay = table.state(at: rows.last!.end, prefs).next.start
                if let gap = table.entries(on: nextDay, prefs).first(where: { $0.isBreak && (!lunch || $0.key == "lunch") }) {
                    return describe(gap)
                }
            }
            if has("after lunch"), lessons.count >= 5 { return describe(lessons[4]) }
            return day + "\n" + gaps.map { gap in
                let time = gap.live(now) ? "\(Campus.left(now, gap.end)) min left" : "\(gap.length) min"
                return "\(gap.summary) (\(time))"
            }.joined(separator: "\n")
        }
        if any(["finish", "finished", "end time", "college end", "classes end", "day end", "go home", "last period", "last class"]) {
            guard let last = lessons.last else { return noClass }
            return "Classes finish at \(Campus.time(last.end)) on \(day).\n\(last.summary)"
        }
        if any(["first class", "first lesson", "college start", "classes start"]) {
            guard let first = lessons.first else { return noClass }
            return describe(first)
        }
        if let key = matchingSubject(normalized) {
            let lab = ["ads","sql","lab"].contains(key)
            let elective = ["choice","pattern","privacy"].contains(key)
            func matches(_ item: Period) -> Bool {
                if lab { return item.key == key || item.key == "lab" || (key == "lab" && ["ads","sql"].contains(item.key)) }
                if elective { return item.key == key || item.key == "choice" || (key == "choice" && ["pattern","privacy"].contains(item.key)) }
                return item.key == key
            }
            let base = max(Campus.midnight(now), table.firstDay)
            let pool = explicit != nil ? lessons : (0...7).flatMap {
                table.entries(on: Campus.day(base, plus: $0), prefs, breaks: false)
            }
            let hits = pool.filter(matches)
            let info = table.subjects[key]!
            if teachers && explicit == nil && !isNext {
                let picked = (key == "choice" || key == "lab") ? hits.first?.subject ?? info : info
                if key == "lab" {
                    return ["Monday", "Tuesday"].enumerated().map { i, name in
                        let labKey = i == 0 ? prefs.mondayLab : prefs.tuesdayLab
                        return "\(name) · \(table.subjects[labKey]!.teacher)"
                    }.joined(separator: "\n")
                }
                return "\(picked.name)\n\(picked.teacher) · \(picked.code)"
            }
            if explicit != nil {
                return hits.isEmpty ? "No \(info.title) on \(day) for your selection." :
                    day + "\n" + hits.map(\.summary).joined(separator: "\n\n")
            }
            if let hit = hits.first(where: { isNext ? $0.start > now : $0.end > now }) {
                return describe(hit)
            }
            return "No matching period for your selection. Check your elective or lab group under the bell."
        }
        if isNext {
            if explicit != nil {
                if let row = lessons.first(where: { $0.start > now }) { return describe(row) }
                return "No more classes on \(day). Your next class is\n\(describe(mood.next))"
            }
            let next = mood.next
            return "\(describe(next))\nStarts in \(Campus.duration(Campus.left(now, next.start)))."
        }
        if explicit != nil && Campus.midnight(date) != Campus.midnight(now) {
            return "\(day) · \(table.room)\n\n" + lessons.map(\.summary).joined(separator: "\n\n")
        }
        if isCurrent || (teachers && explicit == nil) || any(["how long", "ends", "end", "over", "minutes"]) {
            if let current = mood.current {
                let left = Campus.left(now, current.end)
                return "\(current.summary)\n\(left) min left.\n\nUp next · \(describe(mood.next))"
            }
            return "No class right now.\n\nNext · \(describe(mood.next))"
        }
        if explicit != nil || any(["schedule", "timetable", "periods", "classes", "plan"]) {
            if lessons.isEmpty { return noClass }
            return "\(day) · \(table.room)\n\n" + lessons.map(\.summary).joined(separator: "\n\n")
        }
        return "I can look up your college timetable. Try “Who teaches OS?”, “How long is left?”, “Friday at 2 pm” or “When is my next lab?”"
    }

    private func matchingSubject(_ normalized: String) -> String? {
        var best: (key: String, score: Int)?
        for key in table.subjects.keys.sorted() where !["lunch","break"].contains(key) {
            let subject = table.subjects[key]!
            for name in subject.keywords + [subject.code.lowercased(), subject.title.lowercased()] {
                if normalized.contains(" \(name) ") && name.count > (best?.score ?? 0) {
                    best = (key, name.count)
                }
            }
        }
        return best?.key
    }

    private func targetDay(_ words: [String], _ now: Date) -> Date? {
        if words.contains("tomorrow") || words.contains("tmrw") { return Campus.day(now, plus: 1) }
        if words.contains("today") { return now }
        let full = ["monday","tuesday","wednesday","thursday","friday","saturday","sunday"]
        for (i, name) in full.enumerated() where words.contains(name) || words.contains(String(name.prefix(3))) {
            return Campus.day(now, plus: (i - Campus.weekday(now) + 7) % 7)
        }
        return nil
    }

    private func requestedPeriod(_ words: [String]) -> Int? {
        let ordinals = ["first","second","third","fourth","fifth","sixth","seventh"]
        for (i, word) in words.enumerated() {
            if word.first == "p", let n = Int(word.dropFirst()) { return n }
            if ["period","hour","class","lesson"].contains(word) {
                if i + 1 < words.count, let n = Int(words[i+1]) { return n }
                if i > 0 {
                    if let n = ordinals.firstIndex(of: words[i-1]) { return n + 1 }
                    if let n = Int(words[i-1].prefix(while: { $0.isNumber })) { return n }
                }
            }
        }
        return nil
    }

    private func requestedTime(_ line: String, on day: Date) -> Date? {
        let pattern = #"\b(?:at\s+)?(\d{1,2})(?:[:.](\d{2}))?\s*(am|pm)?\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let found = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) else { return nil }
        func capture(_ n: Int) -> String {
            guard let r = Range(found.range(at: n), in: line) else { return "" }
            return String(line[r])
        }
        guard var hour = Int(capture(1)), hour < 24 else { return nil }
        let minute = Int(capture(2)) ?? 0
        let suffix = capture(3)
        guard minute < 60, !capture(2).isEmpty || !suffix.isEmpty || capture(0).hasPrefix("at") else { return nil }
        if suffix == "pm" && hour < 12 { hour += 12 }
        if suffix == "am" && hour == 12 { hour = 0 }
        if suffix.isEmpty && (1...4).contains(hour) { hour += 12 }
        return Campus.at(day, "\(hour):\(minute)")
    }
}
