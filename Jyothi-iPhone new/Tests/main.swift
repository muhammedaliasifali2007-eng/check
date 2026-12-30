import Foundation

let t = try Schedule.read(URL(fileURLWithPath: "Jyothi/Timetable.json"))
var p = Preferences()
let mon = Campus.date("2026-12-07")
func at(_ d: Int, _ clock: String) -> Date { Campus.at(Campus.day(mon, plus: d), clock) }
func live(_ d: Int, _ clock: String) -> Period? { t.state(at: at(d, clock), p).current }
func next(_ d: Int, _ clock: String) -> Period { t.state(at: at(d, clock), p).next }
var total = 0
func check(_ yes: @autoclosure () -> Bool, _ label: String, line: Int = #line) {
    total += 1
    if !yes() { fatalError("Line \(line) · \(label)") }
}

check(Campus.weekday(mon) == 0, "weekday")
check(t.entries(on: at(-7, "09:00"), p).isEmpty, "before effective date")
check(next(-4, "09:00").start == at(0, "09:00"), "first day")
check(live(0, "08:59") == nil, "before college")
check(live(0, "09:00")?.number == 1, "start inclusive")
check(live(0, "09:49")?.key == "coa", "first subject")
check(live(0, "09:50")?.key == "lab", "end exclusive")
check(live(0, "10:40")?.key == "break", "morning break")
check(live(0, "10:50")?.number == 3, "after break")
check(live(2, "12:30")?.length == 50, "ordinary lunch")
check(live(4, "13:49")?.key == "lunch", "Friday lunch")
check(live(4, "13:50")?.number == 5, "Friday fifth period")
check(live(4, "14:30")?.key == "break", "Friday short break")
check(live(4, "14:40")?.title == "Database Systems (T)", "Friday T")
check(live(3, "10:50")?.suffix == " (R)", "R")
check(live(4, "15:20")?.length == 40, "Friday last period")
check(live(4, "16:00") == nil, "Friday dismissal")
check(next(4, "16:00").start == at(7, "09:00"), "Friday rollover")
check(next(5, "11:00").start == at(7, "09:00"), "Saturday")
check(next(6, "23:59").start == at(7, "09:00"), "Sunday")
check(Campus.left(at(0,"09:45").addingTimeInterval(1), at(0,"09:50")) == 5, "round up")
check(Campus.left(at(0,"09:50"), at(0,"09:50")) == 0, "never negative")
check(Campus.time(at(4, "13:50")) == "1:50 PM", "India time")

let keys = [
    ["coa","lab","lab","lab","ethics","math","os"],
    ["dbms","choice","os","coa","lab","lab","lab"],
    ["coa","math","dbms","pt","choice","hon","hon"],
    ["math","choice","coa","dbms","skill","skill","skill"],
    ["os","ethics","os","math","choice","dbms","coa"]
]
for i in 0..<5 {
    let rows = t.entries(on: at(i, "09:00"), p)
    check(rows.count == 10, "three breaks")
    check(rows.filter { !$0.isBreak }.map(\.key) == keys[i], "grid")
    check(rows.first?.start == at(i,"09:00") && rows.last?.end == at(i,"16:00"), "day boundaries")
    for (a,b) in zip(rows, rows.dropFirst()) {
        check(a.end == b.start, "no overlap or unlabelled gap")
    }
    for row in rows {
        check(live(i, Campus.form(row.start,"HH:mm"))?.id == row.id, "row boundary")
        check(row.length > 0 && (0...6).contains(row.subject.color), "length and palette")
    }
}
p.mondayLab = "ads"
p.tuesdayLab = "sql"
p.elective = "privacy"
check(next(0, "09:30").subject.teacher.contains("Leeshma"), "Monday lab")
check(live(1, "14:45")?.subject.teacher.contains("Neenu"), "Tuesday lab")
check(live(4, "14:10")?.subject.teacher.contains("Linta"), "elective")
check(t.reminders(after: mon, p).isEmpty, "alerts off by default")
p.enabled = true
let notices = t.reminders(after: mon, p)
check(notices.count == 62, "rolling capacity")
check(Set(notices.map(\.id)).count == 62, "unique identifiers")
check(notices[0].when == at(0, "09:45") && notices[0].title.contains("5 minutes"), "first advance alert")
check(notices[1].when == at(0, "09:50") && notices[1].body.contains("Anjali"), "next faculty")
check(notices[3].when == at(0, "10:40") && notices[3].body.contains("10:50"), "break before lab")
check(notices[7].title.contains("Lunch") && notices[7].body.contains("1:20 PM"), "lunch message")
check(notices[13].body.contains("Neenu"), "next morning")
check(notices[0].components.timeZone == Campus.zone, "time zone of alarm")
check(t.reminders(after: at(0,"09:45"),p).first?.when == at(0,"09:50"), "no expired alerts")
for i in 0..<5 {
    let dayNotices = t.reminders(after: at(i, "08:59"), p)
    for row in t.entries(on: at(i, "09:00"), p, breaks: false) {
        check(dayNotices[(row.number-1)*2].when == row.end.addingTimeInterval(-300), "every warning")
        let end = dayNotices[(row.number-1)*2+1]
        check(end.when == row.end, "every end")
        check(end.body.contains(t.state(at: row.end, p).next.subject.teacher), "next teacher")
    }
}
let fri = t.reminders(after: at(4, "09:00"), p)
check(fri[7].body.contains("1:50 PM"), "Friday after lunch")
check(fri[11].when == at(4,"15:20"), "Friday sixth transition")
check(fri[13].body.contains("Mon") && fri[13].body.contains("Sandeep"), "Friday to Monday notification")
check(fri[14].when == at(7,"09:45"), "no weekend notices")
p.weekly = true
let repeating = t.reminders(after: at(1,"11:34"),p)
check(repeating.count == 56 && repeating.allSatisfy(\.weekly), "weekly capacity")
check(repeating.allSatisfy { $0.components.weekday != nil && $0.components.day == nil }, "recurrence")
check(Set(repeating.map(\.id)).count == 56, "unique weekly identifiers")
check((0..<5).map { t.entries(on: at($0, "09:00"), p, breaks: false, grouped: true).count }
      == [5, 5, 6, 5, 7], "weekly teaching blocks")
check(t.entries(on: mon, p, breaks: false, grouped: true)[1].hours == "2–4", "lab grouping")
p.weekly = false
p.warnings = false
check(t.reminders(after: mon,p).count == 35, "single alert type")
p.changes = false
check(t.reminders(after: mon,p).isEmpty, "all types off")

let bot = Assistant(table: t, prefs: p)
func ask(_ text: String, contains answer: String) {
    let result = bot.reply(to: text, at: at(0, "09:45"))
    check(result.contains(answer), "\(text) wanted \(answer), got \(result)")
}
ask("Who teaches OS?", contains: "Bineesh")
ask("How long is left?", contains: "5 min left")
ask("What’s next?", contains: "ADS Lab")
ask("Friday at 2 pm", contains: "Linta")
ask("What's my next lab?", contains: "Leeshma")
ask("Period 4 on Wednesday", contains: "PT / Library")
ask("Thursday 3rd hour", contains: "(R)")
ask("Tomorrow's timetable", contains: "Database Systems")
ask("When is Friday lunch?", contains: "80 min")
ask("Saturday", contains: "No classes")
ask("Which classroom?", contains: "WAB 407")
ask("Who teaches my elective?", contains: "Linta")
ask("How many periods are left today?", contains: "7 periods")
ask("What period is it?", contains: "Computer Architecture")
ask("Who takes the next period today?", contains: "Anjali")
print("Passed \(total) checks for S4 AD B.")
