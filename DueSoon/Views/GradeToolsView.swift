import SwiftUI

/// Pro: "What do I need on the final?" — the single most-Googled grade question.
struct GradeToolsView: View {
    @Environment(DueStore.self) private var store
    @State private var current: Double = 87
    @State private var finalWeight: Double = 30
    @State private var target: Double = 90
    @State private var showPaywall = false

    private var needed: Double {
        let w = finalWeight / 100
        guard w > 0 else { return .nan }
        return (target - current * (1 - w)) / w
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 6) {
                        Text("You need")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Text(needed.isFinite ? String(format: "%.1f%%", needed) : "—")
                            .font(.system(size: 56, weight: .heavy, design: .rounded))
                            .foregroundStyle(color)
                            .contentTransition(.numericText())
                            .blur(radius: store.state.isPro ? 0 : 8)
                        Text("on the final to finish with \(Int(target))%")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Text(verdict).font(.footnote.weight(.semibold)).foregroundStyle(color)
                            .padding(.top, 4)
                            .opacity(store.state.isPro ? 1 : 0)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .overlay {
                        if !store.state.isPro {
                            Button { showPaywall = true } label: {
                                Label("Unlock with Pro", systemImage: "lock.fill")
                                    .font(.headline).padding(.horizontal, 18).padding(.vertical, 10)
                                    .background(Palette.brandGradient, in: Capsule())
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                }

                Section("Your numbers") {
                    slider("Current grade", value: $current, range: 0...100, suffix: "%")
                    slider("Final exam weight", value: $finalWeight, range: 1...100, suffix: "%")
                    slider("Grade you want", value: $target, range: 50...100, suffix: "%")
                }

                Section("Quick targets") {
                    HStack {
                        ForEach([("A", 93.0), ("A-", 90.0), ("B+", 87.0), ("B", 83.0), ("C", 73.0)], id: \.0) { letter, cut in
                            Button(letter) { withAnimation { target = cut } }
                                .buttonStyle(.bordered)
                                .tint(target == cut ? Palette.brand : .secondary)
                        }
                    }
                }
            }
            .navigationTitle("Final Grade")
            .sheet(isPresented: $showPaywall) { PaywallView() }
        }
    }

    private var color: Color {
        guard needed.isFinite else { return .secondary }
        if needed <= 0 { return .green }
        if needed <= 85 { return Palette.brand }
        if needed <= 100 { return .orange }
        return .red
    }

    private var verdict: String {
        guard needed.isFinite else { return "" }
        if needed <= 0 { return "You've already locked it in. 🎉" }
        if needed <= 70 { return "Very doable." }
        if needed <= 90 { return "Solid studying gets you there." }
        if needed <= 100 { return "Tough but possible — start early." }
        return "Not reachable on the final alone. Ask about extra credit."
    }

    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, suffix: String) -> some View {
        VStack(alignment: .leading) {
            HStack {
                Text(title)
                Spacer()
                Text("\(Int(value.wrappedValue))\(suffix)").monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(value: value, in: range, step: 1)
        }
    }
}
