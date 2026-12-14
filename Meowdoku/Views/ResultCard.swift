import SwiftUI

struct ResultButton: Identifiable {
    enum Style { case prominent, bordered }
    let id = UUID()
    let title: String
    let style: Style
    let tint: Color
    let action: () -> Void
}

/// A celebratory / commiserating overlay shown at the end of a game.
struct ResultCard: View {
    let won: Bool
    let title: String
    let subtitle: String
    var accessory: AnyView? = nil
    let buttons: [ResultButton]

    @State private var bounce = false
    @ScaledMetric(relativeTo: .title) private var winCatSize: CGFloat = 128
    @ScaledMetric(relativeTo: .title) private var loseCatSize: CGFloat = 112

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            if won { ConfettiView().ignoresSafeArea() }
            // Scrolls only when a short canvas can't hold the whole card.
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 16) {
                        Group {
                            if won {
                                CelebrationCat(style: PlayerProfile.shared.catStyle)
                                    .frame(width: catSize(winCatSize, in: geo.size.width),
                                           height: catSize(winCatSize, in: geo.size.width))
                            } else {
                                CommiserationCat(style: PlayerProfile.shared.catStyle)
                                    .frame(width: catSize(loseCatSize, in: geo.size.width),
                                           height: catSize(loseCatSize, in: geo.size.width))
                            }
                        }

                        Text(title).font(.title.bold()).foregroundStyle(.white)
                        Text(subtitle)
                            .font(.callout).foregroundStyle(.white.opacity(0.8))
                            .multilineTextAlignment(.center)

                        if let accessory { accessory }

                        VStack(spacing: 10) {
                            ForEach(buttons) { b in
                                Button(action: b.action) {
                                    Text(b.title).font(.headline).frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(b.style == .prominent ? b.tint : Color.white.opacity(0.16))
                            }
                        }
                        .padding(.top, 4)
                    }
                    .padding(28)
                    .frame(maxWidth: 360)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24))
                    .environment(\.colorScheme, .dark)   // the card's text is white; keep the grouped fill dark in light mode too
                    .padding(24)
                    .frame(maxWidth: .infinity, minHeight: geo.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .transition(.opacity)
        .onAppear { bounce = true }
    }

    /// The Dynamic Type–scaled cat size, clamped to the card's inner width so it
    /// can't overflow a narrow canvas (closed Duo, Split View).
    private func catSize(_ scaled: CGFloat, in available: CGFloat) -> CGFloat {
        let inner = min(360, available - 48) - 56
        return max(64, min(scaled, inner))
    }
}
