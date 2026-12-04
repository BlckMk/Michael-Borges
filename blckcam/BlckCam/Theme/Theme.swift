import SwiftUI
import UIKit

// Visual da família Blck: fundo preto, cartões escuros arredondados,
// destaque em gradiente lima (#243100 → #DBEF90) e fonte Urbanist.

extension UIColor {
    convenience init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        if s.count == 6 {
            self.init(red: CGFloat((v >> 16) & 0xFF) / 255,
                      green: CGFloat((v >> 8) & 0xFF) / 255,
                      blue: CGFloat(v & 0xFF) / 255,
                      alpha: 1)
        } else {
            self.init(white: 0.5, alpha: 1)
        }
    }

    var hexString: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        func c(_ x: CGFloat) -> Int { Int((min(max(x, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", c(r), c(g), c(b))
    }
}

extension Color {
    init(hex: String) { self.init(uiColor: UIColor(hex: hex)) }
}

enum BC {
    static let bg = Color.black
    static let s1 = Color(hex: "#0E0E10")
    static let s2 = Color(hex: "#17171A")
    static let s3 = Color(hex: "#222226")
    static let line = Color(hex: "#1F1F23")
    static let ink = Color.white
    static let soft = Color(hex: "#F5F5F8")
    static let mut = Color(hex: "#8B8B92")
    static let acc = Color(hex: "#DBEF90")
    static let acc2 = Color(hex: "#A9C94A")
    static let deep = Color(hex: "#243100")
    static let accInk = Color(hex: "#0B0F00")
    static let grad = LinearGradient(
        colors: [Color(hex: "#2F4100"), Color(hex: "#7D9A1E"), Color(hex: "#DBEF90")],
        startPoint: .topLeading, endPoint: .bottomTrailing)
}

extension Font {
    /// Urbanist nos pesos incluídos no app (300, 400, 500, 600).
    static func urb(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .custom(urbanistName(weight), size: size)
    }

    static func urbanistName(_ weight: Font.Weight) -> String {
        if weight == .light || weight == .thin || weight == .ultraLight { return "Urbanist-Light" }
        if weight == .medium { return "Urbanist-Medium" }
        if weight == .semibold || weight == .bold || weight == .heavy || weight == .black { return "Urbanist-SemiBold" }
        return "Urbanist-Regular"
    }
}

// MARK: - Botões

struct AccentButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.urb(17, .semibold))
            .foregroundStyle(BC.accInk)
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, 20)
            .background(BC.grad, in: Capsule())
            .shadow(color: BC.acc2.opacity(isEnabled ? 0.45 : 0), radius: 18, y: 8)
            .opacity(isEnabled ? 1 : 0.35)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct GhostButtonStyle: ButtonStyle {
    var compact = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.urb(compact ? 14 : 16, .semibold))
            .foregroundStyle(BC.ink)
            .frame(minHeight: compact ? 38 : 52)
            .padding(.horizontal, compact ? 14 : 22)
            .background(BC.s2, in: Capsule())
            .overlay(Capsule().stroke(BC.s3, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

// MARK: - Cartões, chips e brilho

struct CardModifier: ViewModifier {
    var padding: CGFloat = 20
    var radius: CGFloat = 28
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(BC.s1, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(BC.line, lineWidth: 1))
    }
}

extension View {
    func bcCard(padding: CGFloat = 20, radius: CGFloat = 28) -> some View {
        modifier(CardModifier(padding: padding, radius: radius))
    }
}

struct Chip: View {
    let title: String
    var selected = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.urb(15, selected ? .semibold : .medium))
                .foregroundStyle(selected ? BC.accInk : Color(hex: "#D6D6DC"))
                .padding(.horizontal, 18)
                .frame(minHeight: 42)
                .background {
                    if selected { Capsule().fill(BC.grad) } else { Capsule().fill(BC.s1) }
                }
                .overlay(Capsule().stroke(selected ? Color.clear : BC.s3, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

/// Brilho lima desfocado usado atrás de títulos e cartões.
struct Glow: View {
    var size: CGFloat = 340
    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [BC.acc.opacity(0.55), BC.acc2.opacity(0.28), .clear],
                                 center: .center, startRadius: 0, endRadius: size / 2))
            .frame(width: size, height: size)
            .blur(radius: 40)
            .allowsHitTesting(false)
    }
}

struct BrandTitle: View {
    var size: CGFloat = 20
    var body: some View {
        HStack(spacing: 0) {
            Text("Blck").font(.urb(size, .semibold))
            Text("Cam").font(.urb(size, .light)).foregroundStyle(BC.acc)
        }
    }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkle").font(.system(size: 13))
            Text(text).font(.urb(20, .medium))
        }
        .foregroundStyle(BC.ink)
    }
}

/// Mensagem de aviso: o app avisa em vez de bloquear.
struct WarningNote: View {
    let text: String
    var body: some View {
        Label(text, systemImage: "exclamationmark.circle")
            .font(.urb(14))
            .foregroundStyle(BC.mut)
    }
}

// MARK: - Números em pt-BR

enum Fmt {
    static let ptBR = Locale(identifier: "pt_BR")
    static func meters(_ v: Float) -> String {
        Double(v).formatted(.number.precision(.fractionLength(2)).locale(ptBR)) + " m"
    }
    static func area(_ v: Double) -> String {
        v.formatted(.number.precision(.fractionLength(1)).locale(ptBR)) + " m²"
    }
    static func date(_ d: Date) -> String {
        d.formatted(.dateTime.day().month(.abbreviated).year().locale(ptBR))
    }
}
