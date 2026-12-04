import SwiftUI
import simd

enum PlanStyle {
    case dark   // na tela do app
    case paper  // para PDF/imagem: fundo branco, traço preto

    var background: Color { self == .dark ? .black : .white }
    var floor: Color { self == .dark ? Color(hex: "#17171A") : Color(hex: "#F1F1EE") }
    var wall: Color { self == .dark ? .white : Color(hex: "#111111") }
    var text: Color { self == .dark ? Color(hex: "#B8B8BF") : Color(hex: "#333333") }
    var accent: Color { self == .dark ? Color(hex: "#DBEF90") : Color(hex: "#5B7A0E") }
    var furniture: Color { self == .dark ? Color(hex: "#5C5C63") : Color(hex: "#9A9AA0") }
}

/// Planta baixa 2D com cotas das paredes, portas, janelas, móveis e área.
struct FloorPlanView: View {
    let geometry: RoomGeometry
    var style: PlanStyle = .dark
    var showFurniture = true

    var body: some View {
        Canvas { ctx, size in
            FloorPlanDrawer(g: geometry, style: style, showFurniture: showFurniture).draw(in: &ctx, size: size)
        }
        .background(style.background)
    }
}

struct FloorPlanDrawer {
    let g: RoomGeometry
    let style: PlanStyle
    let showFurniture: Bool

    func draw(in ctx: inout GraphicsContext, size: CGSize) {
        let b = g.bounds
        let w = CGFloat(max(b.max.x - b.min.x, 0.5))
        let h = CGFloat(max(b.max.y - b.min.y, 0.5))
        let pad: CGFloat = 54
        let scale = min((size.width - pad * 2) / w, (size.height - pad * 2) / h)
        let ox = (size.width - w * scale) / 2
        let oy = (size.height - h * scale) / 2

        func pt(_ v: SIMD2<Float>) -> CGPoint {
            CGPoint(x: ox + CGFloat(v.x - b.min.x) * scale, y: oy + CGFloat(v.y - b.min.y) * scale)
        }
        let center = pt(g.centroid)
        let wallW = max(3, 0.12 * scale)

        // Piso
        if g.floorPolygon.count >= 3 {
            var p = Path()
            p.addLines(g.floorPolygon.map(pt))
            p.closeSubpath()
            ctx.fill(p, with: .color(style.floor))
        }

        // Móveis
        if showFurniture {
            for o in g.objects {
                var p = Path()
                p.addLines(o.corners.map(pt))
                p.closeSubpath()
                ctx.fill(p, with: .color(style.furniture.opacity(0.25)))
                ctx.stroke(p, with: .color(style.furniture), lineWidth: 1)
                let r = p.boundingRect
                if r.width > 44 && r.height > 18 {
                    ctx.draw(Text(o.label).font(.urb(10, .medium)).foregroundColor(style.text),
                             at: pt(o.center), anchor: .center)
                }
            }
        }

        // Paredes
        for s in g.walls {
            var p = Path()
            p.move(to: pt(s.a)); p.addLine(to: pt(s.b))
            ctx.stroke(p, with: .color(style.wall), style: StrokeStyle(lineWidth: wallW, lineCap: .square))
        }

        // Vãos (sem porta)
        for s in g.openings {
            var p = Path()
            p.move(to: pt(s.a)); p.addLine(to: pt(s.b))
            ctx.stroke(p, with: .color(style.floor), style: StrokeStyle(lineWidth: wallW + 2, lineCap: .butt))
        }

        // Janelas: linha dupla
        for s in g.windows {
            let a = pt(s.a), c = pt(s.b)
            var gap = Path()
            gap.move(to: a); gap.addLine(to: c)
            ctx.stroke(gap, with: .color(style.background), style: StrokeStyle(lineWidth: wallW, lineCap: .butt))
            let n = normal(a, c, toward: center) * (wallW / 3)
            for k: CGFloat in [-1, 1] {
                var l = Path()
                l.move(to: a + n * k); l.addLine(to: c + n * k)
                ctx.stroke(l, with: .color(style.accent), lineWidth: 1.5)
            }
        }

        // Portas: vão + folha + arco de abertura (para dentro do cômodo)
        for s in g.doors {
            let a = pt(s.a), c = pt(s.b)
            var gap = Path()
            gap.move(to: a); gap.addLine(to: c)
            ctx.stroke(gap, with: .color(style.floor), style: StrokeStyle(lineWidth: wallW + 2, lineCap: .butt))
            let r = hypot(c.x - a.x, c.y - a.y)
            guard r > 1 else { continue }
            let d = CGPoint(x: (c.x - a.x) / r, y: (c.y - a.y) / r)
            let n = normal(a, c, toward: center)
            var leaf = Path()
            leaf.move(to: a); leaf.addLine(to: a + n * r)
            ctx.stroke(leaf, with: .color(style.wall), lineWidth: 1.5)
            var arc = Path()
            for i in 0...16 {
                let t = CGFloat(i) / 16 * .pi / 2
                let q = a + d * (r * cos(t)) + n * (r * sin(t))
                if i == 0 { arc.move(to: q) } else { arc.addLine(to: q) }
            }
            ctx.stroke(arc, with: .color(style.wall.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }

        // Cotas das paredes (do lado de fora)
        for s in g.walls where s.length > 0.3 {
            let a = pt(s.a), c = pt(s.b)
            let out = normal(a, c, toward: center) * -1
            let m = CGPoint(x: (a.x + c.x) / 2, y: (a.y + c.y) / 2) + out * (wallW / 2 + 12)
            ctx.draw(Text(Fmt.meters(s.length)).font(.urb(11, .semibold)).foregroundColor(style.text),
                     at: m, anchor: .center)
        }

        // Área no centro
        if g.area > 0 {
            ctx.draw(Text(Fmt.area(g.area)).font(.urb(16, .semibold)).foregroundColor(style.accent),
                     at: center, anchor: .center)
        }
    }

    /// Normal unitária do segmento a→c apontando para `p`.
    private func normal(_ a: CGPoint, _ c: CGPoint, toward p: CGPoint) -> CGPoint {
        let len = max(hypot(c.x - a.x, c.y - a.y), 0.001)
        var n = CGPoint(x: -(c.y - a.y) / len, y: (c.x - a.x) / len)
        let m = CGPoint(x: (a.x + c.x) / 2, y: (a.y + c.y) / 2)
        if (p.x - m.x) * n.x + (p.y - m.y) * n.y < 0 { n = n * -1 }
        return n
    }
}

private func + (l: CGPoint, r: CGPoint) -> CGPoint { CGPoint(x: l.x + r.x, y: l.y + r.y) }
private func * (l: CGPoint, r: CGFloat) -> CGPoint { CGPoint(x: l.x * r, y: l.y * r) }

/// Folha de planta para exportar (PDF/PNG): cabeçalho + planta + legenda.
struct PlanSheet: View {
    let projectName: String
    let roomName: String
    let geometry: RoomGeometry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(roomName).font(.urb(22, .semibold))
                    Text(projectName).font(.urb(13)).foregroundStyle(Color(hex: "#555555"))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Área: \(Fmt.area(geometry.area))").font(.urb(13, .semibold))
                    Text("Pé-direito: \(Fmt.meters(geometry.wallHeight))").font(.urb(12))
                    Text(Fmt.date(Date())).font(.urb(11)).foregroundStyle(Color(hex: "#777777"))
                }
            }
            .foregroundStyle(Color(hex: "#111111"))
            FloorPlanView(geometry: geometry, style: .paper)
            Text("Gerado pelo BlckCam a partir de scan LiDAR. Medidas aproximadas: confira antes de executar obras.")
                .font(.urb(9)).foregroundStyle(Color(hex: "#777777"))
        }
        .padding(28)
        .background(Color.white)
    }
}
