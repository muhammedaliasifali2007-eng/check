import SwiftUI

struct Week: View {
    @Binding var selected: PeriodSelection?
    let classes: Namespace.ID
    @EnvironmentObject private var model: Planner
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Namespace private var bar
    @State private var picked: Int?
    @State private var showBreaks = true
    @State private var stripWidth: CGFloat = 0

    var body: some View {
        ZStack {
            Aurora()
            TimelineView(.everyMinute) { tick in
                let date = max(tick.date, model.table.firstDay)
                let index = Campus.weekday(date)
                let monday = Campus.day(date, plus: index > 4 ? 7 - index : -index)
                let active = picked ?? (index > 4 ? 0 : index)
                let day = Campus.day(monday, plus: active)
                let entries = model.table.entries(on: day, model.preferences, breaks: showBreaks)
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Timetable").titleType(32)
                            Text("AI & Data Science   ·   \(model.table.section)").font(.subheadline).foregroundStyle(Ink.muted)
                        }
                        Spacer()
                        Button {
                            withAnimation(reduced ? nil : .snappy) { picked = nil }
                        } label: {
                            Image(systemName: "calendar.badge.clock").frame(width: 45, height: 45).crystal(23, interactive: true)
                        }.accessibilityLabel("Go to the current school day")
                    }
                    weekdayStrip(monday, active: active)
                    HStack {
                        Text(Campus.form(day, "EEEE, d MMM")).titleType(20)
                        Spacer()
                        Button {
                            withAnimation(reduced ? nil : .smooth) { showBreaks.toggle() }
                        } label: {
                            Label("Breaks", systemImage: showBreaks ? "checkmark.circle.fill" : "circle")
                                .font(.subheadline.weight(.medium)).foregroundStyle(showBreaks ? Ink.mint : .white)
                                .frame(minHeight: 40)
                        }.accessibilityValue(showBreaks ? "Shown" : "Hidden")
                    }
                    ScrollView(showsIndicators: false) {
                        Agenda(entries: entries, now: tick.date, selected: $selected, classes: classes, origin: "week")
                            .padding(.bottom, 22)
                    }
                    .id(active)
                    .transition(reduced ? .opacity : .opacity.combined(with: .offset(y: 14)))
                    .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded { drag in
                        let d = drag.translation
                        guard abs(d.width) > 1.5 * abs(d.height) else { return }
                        withAnimation(reduced ? nil : .snappy) {
                            picked = min(4, max(0, active + (d.width < 0 ? 1 : -1)))
                        }
                    })
                }
                .padding(.horizontal, 19).padding(.top, 12)
            }
        }.foregroundStyle(.white)
    }

    private func weekdayStrip(_ monday: Date, active: Int) -> some View {
        GlassGroup(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(0..<5, id: \.self) { i in
                    let date = Campus.day(monday, plus: i)
                    let selectedDay = i == active
                    Button {
                        withAnimation(reduced ? nil : .spring(response: 0.44, dampingFraction: 0.72)) {
                            picked = i
                        }
                    } label: {
                        VStack(spacing: 4) {
                            Text(Campus.form(date, "EEE")).font(.caption.weight(.medium))
                            Text(Campus.form(date, "d")).font(.system(.title3, design: .rounded, weight: .bold))
                        }
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(selectedDay ? Ink.base : .white)
                        .frame(maxWidth: .infinity).padding(.vertical, 11)
                        .background { if selectedDay { dayLens } }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(Press())
                    .accessibilityLabel(Campus.form(date, "EEEE, d MMMM"))
                    .accessibilityAddTraits(selectedDay ? .isSelected : [])
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            stripWidth = width
        }
        .simultaneousGesture(DragGesture(minimumDistance: 8).onChanged { drag in
            guard stripWidth > 0, abs(drag.translation.width) > abs(drag.translation.height) else { return }
            let stride = (stripWidth + 4) / 5
            let target = min(4, max(0, Int((drag.location.x + 2) / stride)))
            guard target != active else { return }
            withAnimation(reduced ? nil : .spring(response: 0.29, dampingFraction: 0.8)) {
                picked = target
            }
        })
        .padding(6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(.white.opacity(0.16)))
        .sensoryFeedback(.selection, trigger: active)
    }

    @ViewBuilder private var dayLens: some View {
        let lens = RoundedRectangle(cornerRadius: 20, style: .continuous)
        if #available(iOS 26.0, *) {
            Color.clear
                .glassEffect(.regular.tint(Ink.mint).interactive(), in: lens)
                .morphGlass("weekday", in: bar, reduced: reduced)
        } else {
            lens.fill(LinearGradient(colors: [Ink.mint, Ink.blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                .matchedGeometryEffect(id: "weekday", in: bar)
        }
    }
}

struct PeriodInfo: View {
    let item: Period
    let configure: () -> Void
    @EnvironmentObject private var model: Planner
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ZStack {
            Aurora()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        SubjectIcon(item: item, size: 56)
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44)
                                .crystal(22, interactive: true)
                        }.accessibilityLabel("Close")
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(Campus.form(item.start, "EEEE, d MMMM"))   ·   \(item.label)")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(item.tint)
                        Text(item.subject.name + item.suffix).titleType(25)
                    }
                    VStack(alignment: .leading, spacing: 13) {
                        Label("\(item.time)  ·  \(item.length) min", systemImage: "clock")
                        if !item.isBreak {
                            Label(item.subject.teacher, systemImage: "person.fill")
                            Label(item.subject.code + (item.subject.tag.isEmpty ? "" : "   ·   \(item.subject.tag)"),
                                  systemImage: "bookmark.fill")
                            Label("\(model.table.section)  ·  \(model.table.room) (classroom)", systemImage: "mappin.and.ellipse")
                        } else {
                            let next = model.table.state(at: item.start, model.preferences).next
                            Label("Next · \(next.title)\n\(next.subject.teacher)", systemImage: "arrow.forward.circle")
                        }
                    }
                    .font(.subheadline.weight(.medium)).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18).crystal(22)
                    if ["lab","choice","pattern","privacy","sql","ads"].contains(item.key) {
                        if ["privacy","choice"].contains(item.key) {
                            Text("The grid prints 412 for the second elective. The subject list prints 25ADT41N. Check with the department.")
                                .font(.footnote).foregroundStyle(Ink.muted)
                        }
                        Button("Choose my lab and elective", action: configure).font(.headline).foregroundStyle(Ink.mint)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(24)
            }
        }
    }
}
