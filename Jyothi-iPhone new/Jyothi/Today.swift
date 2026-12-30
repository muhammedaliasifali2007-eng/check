import SwiftUI

struct Today: View {
    @Binding var settings: Bool
    @Binding var selected: PeriodSelection?
    let classes: Namespace.ID
    @Namespace private var liveGlass
    @EnvironmentObject private var model: Planner
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        ZStack {
            Aurora()
            TimelineView(.everyMinute) { tick in
                let now = tick.date
                let state = model.table.state(at: now, model.preferences)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 19) {
                        header
                        HStack(alignment: .firstTextBaseline) {
                            Text(Campus.form(now, "EEE, d MMM")).titleType(23)
                            Spacer()
                            LiveClock()
                        }
                        livePanel(state, at: now)
                        if !model.preferences.enabled || !model.allowed {
                            Button { settings = true } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "bell.badge.fill").foregroundStyle(Ink.mint)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("Set up class reminders").font(.subheadline.weight(.semibold))
                                        Text("5 minutes left and who’s next").font(.caption).foregroundStyle(Ink.muted)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption.bold())
                                }
                                .multilineTextAlignment(.leading).foregroundStyle(.white)
                                .padding(15).crystal(22, interactive: true)
                            }.buttonStyle(Press())
                        }
                        let nextDay = Campus.relative(state.next.start, to: now)
                        HStack(alignment: .firstTextBaseline) {
                            Text(state.current == nil ? "Coming up" : "Up next").titleType(23)
                            Spacer()
                            Text(nextDay).font(.subheadline.weight(.medium)).foregroundStyle(Ink.muted)
                        }
                        Agenda(entries: state.upcoming.filter { !$0.isBreak }, now: now, selected: $selected,
                               classes: classes, origin: "upcoming")
                    }
                    .padding(.horizontal, 19).padding(.top, 10).padding(.bottom, 30)
                    .animation(reduced ? nil : .smooth(duration: 0.52), value: state.current?.id)
                }
            }
        }
    }

    private func livePanel(_ state: DayState, at now: Date) -> some View {
        let focus = PeriodSelection(item: state.focus, origin: "live")
        let phase = focus.id + (state.current == nil ? "-next" : "-active")
        return GlassGroup(spacing: 15) {
            VStack(spacing: 15) {
                Button { selected = focus } label: {
                    NowCard(state: state, now: now)
                        .id(phase)
                        .transition(reduced ? .opacity : .scale(scale: 0.96).combined(with: .opacity))
                        .crystal(33, interactive: true)
                        .morphGlass("current-period", in: liveGlass, reduced: reduced)
                        .overlay { GlassEdge(radius: 33).id(phase) }
                        .shadow(color: Ink.base.opacity(0.20), radius: 18, y: 12)
                }
                .buttonStyle(Press())
                .classSource(focus.id, in: classes)
                if let current = state.current, !current.isBreak,
                   let first = state.upcoming.first, first.isBreak {
                    let gap = PeriodSelection(item: first, origin: "next-break")
                    Button { selected = gap } label: {
                        HStack(spacing: 8) {
                            Image(systemName: first.subject.icon).foregroundStyle(Ink.mint)
                            Text("\(first.title) · \(first.length) min")
                            Spacer()
                            Text(Campus.time(first.start)).monospacedDigit()
                        }
                        .font(.subheadline.weight(.medium)).foregroundStyle(.white)
                        .padding(.horizontal, 16).frame(minHeight: 46)
                        .crystal(23, interactive: true)
                        .morphGlass("next-break", in: liveGlass, reduced: reduced)
                    }
                    .buttonStyle(Press())
                    .classSource(gap.id, in: classes)
                    .transition(reduced ? .opacity : .scale(scale: 0.8, anchor: .top).combined(with: .opacity))
                }
            }
        }
        .animation(reduced ? nil : .spring(response: 0.54, dampingFraction: 0.78), value: phase)
    }

    private var header: some View {
        HStack(spacing: 11) {
            Emblem()
            VStack(alignment: .leading, spacing: 3) {
                Text(model.table.college).font(.headline).minimumScaleFactor(0.80).lineLimit(2)
                Text("\(model.table.section)   ·   \(model.table.room)").font(.caption.weight(.medium))
                    .foregroundStyle(Ink.muted)
            }
            Spacer(minLength: 0)
            Button { settings = true } label: {
                let active = model.preferences.hasAlerts && model.allowed
                Image(systemName: active ? "bell.fill" : "bell.badge")
                    .symbolRenderingMode(.palette).foregroundStyle(Ink.mint, Color.white)
                    .font(.system(size: 19, weight: .medium))
                    .frame(width: 46, height: 46).crystal(23, interactive: true)
            }
            .accessibilityLabel("Reminders and class options")
        }
    }
}

struct LiveClock: View {
    var body: some View {
        TimelineView(.periodic(from: Date(), by: 1)) { tick in
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(Campus.form(tick.date, "h:mm:ss a")).font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .monospacedDigit().contentTransition(.numericText())
                Text("IST").font(.caption2.weight(.bold)).foregroundStyle(Ink.muted)
            }
        }.lineLimit(1).minimumScaleFactor(0.8)
    }
}

struct NowCard: View {
    let state: DayState
    let now: Date
    @Environment(\.dynamicTypeSize) private var dynamicType
    private var item: Period { state.focus }
    private var active: Bool { state.current != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(spacing: 9) {
                if active { Signal() } else { Image(systemName: "calendar.badge.clock") }
                Text(active ? (item.isBreak ? "ON BREAK" : "IN CLASS") : "NEXT CLASS").eyebrow()
                Spacer(minLength: 4)
                if !item.isBreak {
                    Text(item.label).font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(.white.opacity(0.11), in: Capsule()).foregroundStyle(.white)
                }
            }
            .foregroundStyle(Ink.mint)
            let layout = dynamicType.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
            layout {
                VStack(alignment: .leading, spacing: 8) {
                    if !active {
                        Text(Campus.relative(item.start, to: now)).font(.subheadline.weight(.semibold))
                            .foregroundStyle(item.tint)
                    }
                    Text(item.title).titleType(27).minimumScaleFactor(0.75)
                        .fixedSize(horizontal: false, vertical: true)
                    if item.isBreak {
                        Text("Next · \(state.next.title)").font(.subheadline.weight(.medium))
                            .foregroundStyle(Ink.muted)
                    } else {
                        Text(item.subject.teacher).font(.subheadline.weight(.medium))
                            .foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Countdown(item: item, now: now, active: active)
            }
            Rectangle().fill(.white.opacity(0.14)).frame(height: 1)
            HStack(spacing: 8) {
                Image(systemName: "clock").foregroundStyle(Ink.mint)
                Text(item.time).monospacedDigit()
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Ink.muted)
            }.font(.subheadline.weight(.semibold))
        }
        .foregroundStyle(Color.white)
        .multilineTextAlignment(.leading)
        .padding(21)
        .background(LinearGradient(colors: [Ink.mint.opacity(0.14), .clear, item.tint.opacity(0.13)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 33, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 33))
        .accessibilityElement(children: .combine)
    }
}

struct Countdown: View {
    let item: Period
    let now: Date
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var ready = false

    var body: some View {
        let minutes = Campus.left(now, active ? item.end : item.start)
        let fraction = active ? item.progress(at: now) : max(0, 1 - Double(minutes) / 1440)
        let value = (ready || reduced) ? max(0.012, fraction) : 0
        let urgent = active && !item.isBreak && minutes <= 5
        let endColor = urgent ? Ink.palette[3] : Ink.mint
        let numeric = active || minutes < 60
        return ZStack {
            Circle().stroke(.white.opacity(0.13), lineWidth: 7)
            Circle().trim(from: 0, to: value)
                .stroke(AngularGradient(colors: [Ink.blue, Ink.lilac, endColor, endColor], center: .center),
                        style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle().fill(endColor).frame(width: 10, height: 10).shadow(color: endColor, radius: 5)
                .offset(y: -49)
                .rotationEffect(.degrees(360 * value))
            VStack(spacing: 0) {
                Text(numeric ? "\(minutes)" : Campus.duration(minutes))
                    .font(.system(size: numeric ? 34 : 22, weight: .semibold, design: .rounded))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.68)
                    .contentTransition(.numericText(countsDown: true))
                Text(active ? "min left" : (numeric ? "min to go" : "to go"))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(urgent ? endColor : Ink.muted)
            }.frame(width: 81)
        }
        .frame(width: 98, height: 98).padding(5)
        .animation(reduced ? nil : .smooth(duration: 0.85), value: value)
        .onAppear { ready = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(active ? "\(minutes) minutes left" : "Starts in \(Campus.duration(minutes))")
    }
}

struct Agenda: View {
    let entries: [Period]
    let now: Date
    @Binding var selected: PeriodSelection?
    let classes: Namespace.ID
    let origin: String
    var body: some View {
        VStack(spacing: 0) {
            ForEach(entries) { item in
                let choice = PeriodSelection(item: item, origin: origin)
                Button { selected = choice } label: {
                    row(item).padding(.vertical, item.isBreak ? 11 : 15)
                        .padding(.horizontal, 15)
                        .background(item.live(now) ? Ink.mint.opacity(0.08) : .clear)
                        .contentShape(Rectangle())
                }
                .buttonStyle(Press())
                .classSource(choice.id, in: classes)
                if item.id != entries.last?.id {
                    Divider().padding(.leading, 65)
                }
            }
        }
        .background(Ink.base.opacity(0.36), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(.white.opacity(0.12)))
    }
    private func row(_ item: Period) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(spacing: 4) {
                Text(Campus.form(item.start, "h:mm")).font(.system(.subheadline, design: .rounded, weight: .bold))
                    .monospacedDigit()
                Text(Campus.form(item.start, "a")).font(.caption2.weight(.bold)).foregroundStyle(Ink.muted)
            }.frame(minWidth: 41)
            if item.isBreak {
                Image(systemName: item.subject.icon).font(.subheadline).frame(width: 34)
                Text("\(item.title) · \(item.length) min").font(.subheadline.weight(.medium))
            } else {
                SubjectIcon(item: item, size: 35)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.system(.body, design: .rounded, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text("P\(item.hours) · \(item.subject.teacher)")
                        .font(.caption).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if item.live(now) { Signal() }
            else { Image(systemName: "chevron.right").font(.caption2.weight(.semibold)).foregroundStyle(.white.opacity(0.4)) }
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(item.isBreak ? Ink.muted : Color.white)
        .opacity(item.end <= now ? 0.68 : 1)
        .accessibilityElement(children: .combine)
    }
}
