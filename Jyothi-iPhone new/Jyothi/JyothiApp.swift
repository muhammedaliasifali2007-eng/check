import SwiftUI

@main
struct JyothiApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var planner = Planner.shared
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Root()
                .environmentObject(planner)
                .environment(\.timeZone, Campus.zone)
                .preferredColorScheme(.dark)
                .task { planner.refresh() }
                .onChange(of: phase) { _, value in
                    if value == .active { planner.refresh() }
                }
        }
    }
}

struct Root: View {
    @State private var settings = false
    @State private var selected: PeriodSelection?
    @Namespace private var classes
    @Environment(\.accessibilityReduceMotion) private var reduced
    #if targetEnvironment(simulator) && DEBUG
    @State private var tab = UserDefaults.standard.integer(forKey: "PreviewTab")
    #else
    @State private var tab = 0
    #endif

    var body: some View {
        TabView(selection: $tab) {
            Today(settings: $settings, selected: $selected, classes: classes)
                .tabItem { Label("Today", systemImage: "clock.fill") }.tag(0)
            Week(selected: $selected, classes: classes)
                .tabItem { Label("Week", systemImage: "calendar") }.tag(1)
            Chat()
                .tabItem { Label("Ask", systemImage: "bubble.left.and.text.bubble.right.fill") }.tag(2)
        }
        .tint(Ink.mint)
        .sensoryFeedback(.selection, trigger: tab)
        .sheet(isPresented: $settings) { SettingsPanel() }
        .sheet(item: $selected) { selection in
            PeriodInfo(item: selection.item) {
                selected = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { settings = true }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .classZoom(selection.id, in: classes, reduced: reduced)
        }
    }
}

// The same class can be visible on the hero, in the list and in Week.
// A distinct source for each keeps the return animation attached to the tapped view.
struct PeriodSelection: Identifiable {
    let item: Period
    let origin: String
    var id: String { origin + "-" + item.id }
}

struct GlassGroup<Content: View>: View {
    let spacing: CGFloat
    let content: Content

    init(spacing: CGFloat, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    @ViewBuilder var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

// A short edge reflection at a period change. No animation loop while reading.
struct GlassEdge: View {
    let radius: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var end = false

    var body: some View {
        let x: CGFloat = end ? 1.4 : -0.4
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(
                LinearGradient(colors: [.clear, Ink.mint.opacity(0.52), .white.opacity(0.96),
                                        Ink.blue.opacity(0.48), .clear],
                               startPoint: UnitPoint(x: x - 0.24, y: 0.24),
                               endPoint: UnitPoint(x: x + 0.24, y: 0.34)),
                lineWidth: 1.35
            )
            .opacity(reduced ? 0 : 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                guard !reduced else { return }
                withAnimation(.easeInOut(duration: 1.35).delay(0.09)) { end = true }
            }
    }
}

enum Ink {
    static let base = Color(red: 0.021, green: 0.049, blue: 0.115)
    static let mint = Color(red: 0.42, green: 0.97, blue: 0.85)
    static let blue = Color(red: 0.42, green: 0.78, blue: 1)
    static let lilac = Color(red: 0.73, green: 0.69, blue: 1)
    static let muted = Color.white.opacity(0.73)
    static let palette: [Color] = [blue, mint, lilac, Color(red: 1, green: 0.79, blue: 0.45),
                                   Color(red: 0.68, green: 0.92, blue: 0.56), Color(red: 1, green: 0.65, blue: 0.79),
                                   Color.white.opacity(0.68)]
}

extension Period {
    var tint: Color { Ink.palette[subject.color] }
}

extension View {
    @ViewBuilder func classSource(_ id: String, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            self.matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }

    @ViewBuilder func classZoom(_ id: String, in namespace: Namespace.ID, reduced: Bool) -> some View {
        if #available(iOS 18.0, *), !reduced {
            self.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
    }

    @ViewBuilder func morphGlass(_ id: String, in namespace: Namespace.ID, reduced: Bool) -> some View {
        if #available(iOS 26.0, *), !reduced {
            self.glassEffectID(id, in: namespace)
                .glassEffectTransition(.matchedGeometry)
        } else {
            self
        }
    }

    @ViewBuilder func crystal(_ radius: CGFloat = 24, interactive: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if #available(iOS 26.0, *) {
            if interactive {
                self.glassEffect(.regular.interactive(), in: shape)
            } else {
                self.glassEffect(.regular, in: shape)
            }
        } else {
            self.background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(.white.opacity(0.16), lineWidth: 0.8))
        }
    }

    func eyebrow() -> some View {
        font(.system(.caption, design: .rounded, weight: .bold)).tracking(1.1)
    }

    func titleType(_ size: CGFloat) -> some View {
        font(.system(size: size, weight: .semibold, design: .rounded))
    }
}

struct Aurora: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @State private var drift = false

    var body: some View {
        GeometryReader { area in
            let w = area.size.width
            let h = area.size.height
            let shifted = drift && !reduced && phase == .active
            ZStack {
                Ink.base
                RadialGradient(colors: [Color(red: 0.03, green: 0.44, blue: 0.53).opacity(0.8), .clear],
                               center: UnitPoint(x: shifted ? 0.05 : 0.55, y: shifted ? 0.30 : 0.03),
                               startRadius: 0, endRadius: w * 0.96)
                RadialGradient(colors: [Color.indigo.opacity(0.68), .clear],
                               center: UnitPoint(x: shifted ? 0.84 : 1.1, y: shifted ? 0.14 : 0.52),
                               startRadius: 5, endRadius: w * 0.96)
                RadialGradient(colors: [Ink.blue.opacity(0.15), .clear],
                               center: .bottomLeading, startRadius: 0, endRadius: w)
                ForEach(0..<4, id: \.self) { i in
                    Ellipse()
                        .stroke(LinearGradient(colors: [.clear, .white.opacity(0.10), Ink.mint.opacity(0.13), .clear],
                                               startPoint: .leading, endPoint: .trailing), lineWidth: 0.8)
                        .frame(width: w * 1.75, height: h * 0.29 + CGFloat(i * 10))
                        .rotationEffect(.degrees(shifted ? -18 : -34))
                        .position(x: w * 0.45, y: h * 0.27 + CGFloat(i * 8))
                }
            }
            .animation(!reduced && phase == .active ? .easeInOut(duration: 13).repeatForever(autoreverses: true) : nil, value: shifted)
        }
        .clipped()
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { drift = true }
    }
}

struct Emblem: View {
    var size: CGFloat = 46
    var body: some View {
        Image("Crest").resizable().scaledToFit().frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct Press: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduced
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.87 : 1)
            .scaleEffect(x: configuration.isPressed && !reduced ? 0.985 : 1,
                         y: configuration.isPressed && !reduced ? 0.956 : 1)
            .animation(reduced ? nil : .spring(response: 0.32, dampingFraction: 0.68),
                       value: configuration.isPressed)
    }
}

struct Signal: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var breathe = false
    var body: some View {
        Circle().fill(Ink.mint).frame(width: 7, height: 7)
            .overlay {
                if !reduced {
                    Circle().stroke(Ink.mint, lineWidth: 1.5)
                        .scaleEffect(breathe ? 2.2 : 1).opacity(breathe ? 0 : 0.9)
                        .animation(.easeOut(duration: 1.8).repeatForever(autoreverses: false), value: breathe)
                }
            }
            .onAppear { breathe = true }
            .accessibilityHidden(true)
    }
}

struct SubjectIcon: View {
    let item: Period
    var size: CGFloat = 44
    var body: some View {
        Image(systemName: item.subject.icon)
            .font(.system(size: size * 0.43, weight: .medium))
            .foregroundStyle(item.tint)
            .frame(width: size, height: size)
            .background(item.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: size * 0.34))
            .accessibilityHidden(true)
    }
}
