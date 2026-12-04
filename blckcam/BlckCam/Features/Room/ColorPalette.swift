import SwiftUI

struct PaintColor: Identifiable, Hashable {
    let name: String
    let hex: String
    var id: String { hex }
}

/// Cores de tinta e acabamentos mais usados em casa. O seletor do iOS cobre qualquer outra cor.
enum Palette {
    static let colors: [PaintColor] = [
        .init(name: "Branco gelo", hex: "#F2F1EC"),
        .init(name: "Off-white", hex: "#EAE4D9"),
        .init(name: "Areia", hex: "#D8CBB3"),
        .init(name: "Fendi", hex: "#BBAE9C"),
        .init(name: "Cinza claro", hex: "#C9CACC"),
        .init(name: "Cinza urbano", hex: "#8E9194"),
        .init(name: "Grafite", hex: "#3E4144"),
        .init(name: "Preto", hex: "#1C1C1E"),
        .init(name: "Verde sálvia", hex: "#A3B18A"),
        .init(name: "Verde oliva", hex: "#6B7348"),
        .init(name: "Verde lima", hex: "#DBEF90"),
        .init(name: "Azul névoa", hex: "#A9BCC9"),
        .init(name: "Azul petróleo", hex: "#2F5D62"),
        .init(name: "Azul marinho", hex: "#1F2E4A"),
        .init(name: "Terracota", hex: "#C46A4A"),
        .init(name: "Rosa antigo", hex: "#D4A5A5"),
        .init(name: "Mostarda", hex: "#D4A537"),
        .init(name: "Madeira clara", hex: "#C8A27A"),
        .init(name: "Madeira escura", hex: "#6E4B33"),
    ]

    static func name(for hex: String?) -> String? {
        guard let hex else { return nil }
        return colors.first { $0.hex.caseInsensitiveCompare(hex) == .orderedSame }?.name
    }
}

/// Fileira de cores + seletor livre.
struct PaletteRow: View {
    let current: String
    let onPick: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ColorPicker("", selection: Binding(
                    get: { Color(hex: current) },
                    set: { onPick(UIColor($0).hexString) }
                ), supportsOpacity: false)
                .labelsHidden()
                .frame(width: 44, height: 44)

                ForEach(Palette.colors) { c in
                    let selected = c.hex.caseInsensitiveCompare(current) == .orderedSame
                    Button { onPick(c.hex) } label: {
                        Circle()
                            .fill(Color(hex: c.hex))
                            .frame(width: 44, height: 44)
                            .overlay(Circle().stroke(selected ? BC.acc : BC.s3, lineWidth: selected ? 3 : 1))
                            .padding(2)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(c.name)
                }
            }
            .padding(.horizontal, 2)
        }
    }
}
