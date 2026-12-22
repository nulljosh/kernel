import SwiftUI

/// The light or dark a saved look needs: Black is dark on true black, Sepia is light on warm paper.
func scheme(for theme: String) -> ColorScheme? {
    switch theme { case "dark", "black": .dark; case "light", "sepia": .light; default: nil }
}

/// Settings > Appearance: five small pages, tap one to wear it. The same tiles as Talli and Machaon.
struct AppearanceTiles: View {
    @Binding var theme: String
    private static let looks: [(id: String, name: LocalizedStringKey, paper: Color, ink: Color)] = [
        ("system", "Auto", .white, .black),
        ("light", "Light", .white, .black),
        ("dark", "Dark", Color(white: 0.11), .white),
        ("sepia", "Sepia", Color(red: 0.957, green: 0.925, blue: 0.847), Color(red: 0.231, green: 0.184, blue: 0.125)),
        ("black", "Black", .black, .white),
    ]

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(Self.looks, id: \.id) { look in
                let on = theme == look.id
                Button { withAnimation(.snappy) { theme = look.id } } label: {
                    VStack(spacing: 6) {
                        ZStack {
                            page(look.paper, look.ink)
                            if look.id == "system" {   // half and half: it follows the device
                                page(Color(white: 0.11), .white).mask(alignment: .trailing) { GeometryReader { g in Rectangle().frame(width: g.size.width / 2).offset(x: g.size.width / 2) } }
                            }
                        }
                        .frame(maxWidth: 72).frame(height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(on ? AnyShapeStyle(amber) : AnyShapeStyle(.primary.opacity(0.15)), lineWidth: on ? 2.5 : 1) }
                        Text(look.name).font(.kernel(.caption, weight: on ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.7)
                            .foregroundStyle(on ? AnyShapeStyle(amber) : AnyShapeStyle(.secondary))
                    }
                    .frame(maxWidth: .infinity).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.vertical, 6)
        .sensoryFeedback(.selection, trigger: theme)
    }

    /// Lines of a page with the word being read lit in gold.
    private func page(_ paper: Color, _ ink: Color) -> some View {
        paper.overlay {
            VStack(alignment: .leading, spacing: 6) {
                bar(ink); HStack(spacing: 4) { bar(ink); Capsule().fill(Color(red: 0.96, green: 0.72, blue: 0.24)).frame(width: 14, height: 6) }; bar(ink); bar(ink).padding(.trailing, 14)
            }
            .padding(10)
        }
    }
    private func bar(_ ink: Color) -> some View { Capsule().fill(ink.opacity(0.35)).frame(height: 4) }
}
