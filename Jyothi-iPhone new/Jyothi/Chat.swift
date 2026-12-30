import SwiftUI

private struct Bubble: Identifiable {
    let id = UUID()
    let text: String
    let student: Bool
}

struct Chat: View {
    @EnvironmentObject private var model: Planner
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var messages: [Bubble] = []
    @State private var draft = ""
    @FocusState private var typing: Bool
    @Namespace private var inputGlass
    private let prompts = ["What’s next?", "How long is left?", "Who teaches OS?", "Friday at 2 pm", "Tomorrow’s timetable"]

    var body: some View {
        ZStack {
            Aurora()
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Emblem(size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Ask Jyothi").titleType(23)
                        Text("Timetable assistant · Offline").font(.caption).foregroundStyle(Ink.muted)
                    }
                    Spacer()
                    if !messages.isEmpty {
                        Button {
                            withAnimation(reduced ? nil : .smooth) { messages.removeAll() }
                        } label: {
                            Image(systemName: "square.and.pencil").frame(width: 44, height: 44).crystal(22, interactive: true)
                        }.accessibilityLabel("New conversation")
                    }
                }.padding(.horizontal, 19).padding(.vertical, 12)
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 13) {
                            if messages.isEmpty {
                                VStack(alignment: .leading, spacing: 12) {
                                    Image(systemName: "bubble.left.and.bubble.right.fill")
                                        .font(.system(size: 38)).foregroundStyle(Ink.mint, Ink.blue)
                                    Text("What’s on your schedule?").titleType(28)
                                    Text("Ask about a teacher, a period or a break. I use your S4 AD B timetable and your class choices.")
                                        .font(.body).foregroundStyle(Ink.muted)
                                    ForEach(prompts, id: \.self) { text in
                                        Button { send(text) } label: {
                                            HStack {
                                                Text(text).font(.subheadline.weight(.medium))
                                                Spacer()
                                                Image(systemName: "arrow.up.right").foregroundStyle(Ink.mint)
                                            }.padding(.horizontal, 17).padding(.vertical, 14).crystal(19, interactive: true)
                                        }.buttonStyle(Press())
                                    }
                                }.padding(.vertical, 20).frame(maxWidth: .infinity, alignment: .leading)
                            }
                            ForEach(messages) { message in
                                HStack {
                                    if message.student { Spacer(minLength: 32) }
                                    Text(message.text)
                                        .textSelection(.enabled)
                                        .font(.body).lineSpacing(3)
                                        .foregroundStyle(message.student ? Ink.base : .white)
                                        .padding(.horizontal, 16).padding(.vertical, 13)
                                        .background(message.student ? Ink.mint : .white.opacity(0.12),
                                                    in: RoundedRectangle(cornerRadius: 21, style: .continuous))
                                    if !message.student { Spacer(minLength: 22) }
                                }
                                .transition(reduced ? .opacity : .scale(scale: 0.92, anchor: .bottom).combined(with: .opacity))
                                .id(message.id)
                            }
                        }.padding(.horizontal, 19).padding(.vertical, 12)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: messages.count) { _, _ in
                        if let last = messages.last {
                            withAnimation(reduced ? nil : .smooth) { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                }
                if !messages.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(prompts, id: \.self) { text in
                                Button(text) { send(text) }.font(.subheadline.weight(.medium))
                                    .padding(.horizontal, 14).padding(.vertical, 10).background(.white.opacity(0.1), in: Capsule())
                            }
                        }.padding(.horizontal, 18)
                    }.padding(.vertical, 5)
                }
                composer
            }
        }.foregroundStyle(.white)
    }

    private var composer: some View {
        let canSend = !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return GlassGroup(spacing: 13) {
            HStack(spacing: 13) {
                TextField("Ask about your timetable", text: $draft)
                    .focused($typing).submitLabel(.send).onSubmit { send(draft) }
                    .padding(.horizontal, 18)
                    .frame(minHeight: 54)
                    .crystal(27)
                    .morphGlass("field", in: inputGlass, reduced: reduced)
                if canSend {
                    Button { send(draft) } label: {
                        sendIcon
                            .morphGlass("send", in: inputGlass, reduced: reduced)
                    }
                    .buttonStyle(Press())
                    .accessibilityLabel("Send question")
                    .transition(reduced ? .opacity : .scale(scale: 0.44, anchor: .leading).combined(with: .opacity))
                }
            }
        }
        .animation(reduced ? nil : .spring(response: 0.42, dampingFraction: 0.72), value: canSend)
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    @ViewBuilder private var sendIcon: some View {
        let arrow = Image(systemName: "arrow.up").font(.headline.weight(.bold))
            .foregroundStyle(Ink.base).frame(width: 54, height: 54)
        if #available(iOS 26.0, *) {
            arrow.glassEffect(.regular.tint(Ink.mint).interactive(), in: Circle())
        } else {
            arrow.background(Ink.mint, in: Circle())
        }
    }

    private func send(_ text: String) {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }
        let assistant = Assistant(table: model.table, prefs: model.preferences)
        let answer = assistant.reply(to: input, at: Date())
        draft = ""
        typing = false
        withAnimation(reduced ? nil : .spring(response: 0.4, dampingFraction: 0.86)) {
            messages.append(Bubble(text: input, student: true))
            messages.append(Bubble(text: answer, student: false))
        }
    }
}
