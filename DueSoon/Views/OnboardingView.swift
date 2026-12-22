import SwiftUI

struct OnboardingView: View {
    @Environment(DueStore.self) private var store
    @State private var page = 0

    var body: some View {
        ZStack {
            Palette.brandGradient.ignoresSafeArea()
            // Only the buttons change the page, so `page` always matches what is on screen.
            Group {
                switch page {
                case 0: hero
                case 1: ConnectFeedPage { withAnimation { page = 2 } }
                default: notifications
                }
            }
            .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)))
            pageDots
        }
    }

    private var pageDots: some View {
        VStack {
            Spacer()
            HStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { i in
                    Circle().fill(.white.opacity(i == page ? 1 : 0.4)).frame(width: 7, height: 7)
                }
            }
            .padding(.bottom, 20)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(page + 1) of 3")
        }
        .ignoresSafeArea(.keyboard)   // stay behind the keyboard instead of riding on top of it
        .allowsHitTesting(false)
    }

    private var hero: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 84, weight: .semibold))
                .foregroundStyle(.white)
                .symbolEffect(.pulse)
            Text("Every deadline.\nZero typing.")
                .font(.system(size: 40, weight: .heavy, design: .rounded))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
            Text("Paste one link from Canvas, Blackboard, Moodle or Brightspace. DueSoon pulls in every assignment, reminds you before it's due, and puts it on your lock screen.")
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 32)
            Spacer()
            Button { withAnimation { page = 1 } } label: {
                Text("Get started").font(.headline).frame(maxWidth: .infinity).padding()
                    .background(.white, in: RoundedRectangle(cornerRadius: 16))
                    .foregroundStyle(Palette.brand)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 60)
        }
    }

    private var notifications: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 72))
                .foregroundStyle(.white)
            Text("Never get surprised\nby a due date again")
                .font(.system(size: 32, weight: .heavy, design: .rounded))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
            Text("We'll remind you a day before anything is due. You can change this anytime.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 32)
            Spacer()
            Button {
                Task {
                    _ = await NotificationScheduler.requestPermission()
                    store.update(rescheduleReminders: true) { $0.onboarded = true }
                }
            } label: {
                Text("Turn on reminders").font(.headline).frame(maxWidth: .infinity).padding()
                    .background(.white, in: RoundedRectangle(cornerRadius: 16))
                    .foregroundStyle(Palette.brand)
            }
            .padding(.horizontal, 32)
            Button("Not now") { store.update { $0.onboarded = true } }
                .foregroundStyle(.white.opacity(0.85))
                .padding(.bottom, 60)
        }
    }
}

/// Paste-a-link screen, reused from onboarding and Settings.
struct ConnectFeedPage: View {
    @Environment(DueStore.self) private var store
    var onDone: () -> Void
    @State private var link = ""
    @State private var lms: LMS = .canvas
    @State private var loading = false
    @State private var error: String?
    @FocusState private var linkFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Connect your classes")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.top, 40)

                Picker("Platform", selection: $lms) {
                    ForEach(LMS.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(lms.steps.enumerated()), id: \.offset) { i, step in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(i + 1)").font(.caption.bold()).frame(width: 22, height: 22)
                                .background(.white.opacity(0.25), in: Circle())
                            Text(step).font(.subheadline)
                        }
                    }
                }
                .foregroundStyle(.white)
                .padding()
                .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))

                HStack {
                    TextField("Paste calendar feed link", text: $link)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .focused($linkFocused)
                        .submitLabel(.done)
                    // The system paste button reads the clipboard without a permission prompt.
                    PasteButton(supportedContentTypes: [.url, .plainText]) { paste($0) }
                        .labelStyle(.iconOnly)
                        .buttonBorderShape(.capsule)
                        .tint(Palette.brand)
                }
                .padding()
                .background(.white, in: RoundedRectangle(cornerRadius: 14))

                if let error {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote).foregroundStyle(.white)
                        .padding(10).background(.red.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
                }

                Button {
                    Task { await connect() }
                } label: {
                    HStack {
                        if loading { ProgressView().tint(Palette.brand) }
                        Text(loading ? "Loading your deadlines…" : "Connect")
                    }
                    .font(.headline).frame(maxWidth: .infinity).padding()
                    .background(.white, in: RoundedRectangle(cornerRadius: 16))
                    .foregroundStyle(Palette.brand)
                }
                .disabled(link.isEmpty || loading)

                Button("Just exploring? Try a demo semester") {
                    store.loadDemo()
                    store.update { $0.onboarded = false }
                    onDone()
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white.opacity(0.9))
                .frame(maxWidth: .infinity)

                Text("Your feed link stays on your phone. DueSoon never asks for your school password.")
                    .font(.caption).foregroundStyle(.white.opacity(0.7))
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 60)
            }
            .padding(.horizontal, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        // The page is always drawn on the brand gradient with a white text field, so keep dark text in dark mode.
        .environment(\.colorScheme, .light)
    }

    private func paste(_ providers: [NSItemProvider]) {
        guard let provider = providers.first else { return }
        if provider.canLoadObject(ofClass: URL.self) {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                Task { @MainActor in link = url.absoluteString }
            }
        } else {
            _ = provider.loadObject(ofClass: String.self) { text, _ in
                guard let text else { return }
                Task { @MainActor in link = text }
            }
        }
    }

    private func connect() async {
        linkFocused = false
        loading = true; error = nil
        defer { loading = false }
        do {
            try await store.addFeed(url: link)
            onDone()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

enum LMS: String, CaseIterable, Identifiable {
    case canvas = "Canvas", blackboard = "Blackboard", moodle = "Moodle", d2l = "D2L"
    var id: String { rawValue }

    var steps: [String] {
        switch self {
        case .canvas:
            return ["Open Canvas in Safari and go to Calendar.",
                    "Scroll to the bottom right and tap \"Calendar Feed\".",
                    "Copy the link and paste it below."]
        case .blackboard:
            return ["Open Blackboard and go to Calendar.",
                    "Open settings (⋯) and choose \"Share calendar\" / \"Get external calendar link\".",
                    "Copy the link and paste it below."]
        case .moodle:
            return ["Open Moodle → Calendar → \"Export calendar\".",
                    "Choose \"All courses\" and \"Recent and next 60 days\", then \"Get calendar URL\".",
                    "Copy the link and paste it below."]
        case .d2l:
            return ["Open Brightspace → Calendar → \"Subscribe\".",
                    "Choose \"All courses\" and copy the subscription link.",
                    "Paste it below."]
        }
    }
}
