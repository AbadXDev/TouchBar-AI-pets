import Cocoa
import QuartzCore

// Mascotas de IA dibujadas por código en cada frame (rectángulos y formas simples).
// Mascotas: Muse (crema con chispita), Codex (verde con remolino) y Cursor (cubo gris).
// Estados: listo (idle), trabajando, te necesito (waiting) y terminado (done).

enum Mood: String { case idle, working, waiting, done }

enum Pet: String, CaseIterable {
    case muse, claude, codex, cursor
    var displayName: String {
        switch self {
        case .muse: return "Muse"
        case .claude: return "Claude"
        case .codex: return "Codex"
        case .cursor: return "Grok Build"
        }
    }
}

struct Scene {
    var pet: Pet
    var mood: Mood
    var t: Double          // segundos desde que empezó este estado
    var title: String
    var subtitle: String
    var details: [String] = []   // vista al mantener presionado: líneas de detalle
}

private func rgb(_ v: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}

private struct Palette {
    var body: CGColor
    var shade: CGColor
    var eye: CGColor
    var accent: CGColor
    var cheek: CGColor
}

private func palette(for pet: Pet) -> Palette {
    switch pet {
    case .muse:
        return Palette(body: rgb(0xFFF1DC), shade: rgb(0xF3D9B8), eye: rgb(0x33241A), accent: rgb(0xF2994A), cheek: rgb(0xF6B8A0))
    case .claude:
        return Palette(body: rgb(0xD97757), shade: rgb(0xB85C3E), eye: rgb(0x2A1B16), accent: rgb(0xFFF1DC), cheek: rgb(0xE8A184))
    case .codex:
        return Palette(body: rgb(0x1FA37F), shade: rgb(0x177A5F), eye: rgb(0xFFFFFF), accent: rgb(0xFFFFFF), cheek: rgb(0x5FC9A7))
    case .cursor:
        return Palette(body: rgb(0xC7C7CC), shade: rgb(0x8E8E93), eye: rgb(0x1C1C1E), accent: rgb(0xFFFFFF), cheek: rgb(0xAEAEB2))
    }
}

private enum C {
    static let sparkGold = rgb(0xF2C14E)
    static let confetti: [CGColor] = [0xF2994A, 0xF2C14E, 0x6FB7E8, 0x8BD17C, 0xE86FA8, 0xFFF1DC].map(rgb)
}

private func fmod(_ a: Double, _ b: Double) -> Double { let r = a.truncatingRemainder(dividingBy: b); return r < 0 ? r + b : r }

private struct LCG {
    var s: UInt64
    init(_ seed: Int) { s = UInt64(truncatingIfNeeded: seed &* 2654435761 &+ 1013904223) | 1 }
    mutating func next() -> Double {
        s = s &* 6364136223846793005 &+ 1442695040888963407
        return Double((s >> 33) & 0xFFFFFF) / Double(0xFFFFFF)
    }
}

enum MascotRenderer {
    /// Dibuja la mascota en `rect` (vista volteada: y crece hacia abajo).
    static func drawMascot(_ c: CGContext, rect: CGRect, pet: Pet, mood: Mood, t: Double) {
        let pal = palette(for: pet)
        let u = rect.height / 15.0          // unidad de píxel
        let cx = rect.midX
        var bob: CGFloat = 0
        switch mood {
        case .idle:    bob = CGFloat(sin(t * 2 * .pi / 2.8)) * 0.35 * u
        case .working: bob = -abs(CGFloat(sin(t * .pi * 3.2))) * 0.9 * u
        case .waiting: bob = CGFloat(sin(t * 2 * .pi / 1.6)) * 0.3 * u
        case .done:    bob = -abs(CGFloat(sin(t * .pi * 2.4))) * 1.4 * u
        }
        let ground = rect.maxY - 0.6 * u
        let bodyW = 11 * u, bodyH = 10.5 * u
        let bodyX = cx - bodyW / 2
        let bodyY = ground - bodyH + bob

        if mood == .done { drawConfetti(c, rect: rect, t: t, u: u) }

        // Pies
        c.setFillColor(pal.shade)
        let footLift: CGFloat = (mood == .working || mood == .done) ? abs(CGFloat(sin(t * .pi * 3.2))) * 0.8 * u : 0
        c.fill(CGRect(x: bodyX + 1.2 * u, y: ground - 0.9 * u - footLift, width: 3 * u, height: 0.9 * u))
        c.fill(CGRect(x: bodyX + bodyW - 4.2 * u, y: ground - 0.9 * u - (0.8 * u - footLift), width: 3 * u, height: 0.9 * u))

        // Cuerpo según la mascota
        if pet == .cursor {
            drawCubeBody(c, x: bodyX, y: bodyY, w: bodyW, h: bodyH, u: u, pal: pal)
        } else {
            c.setFillColor(pal.body)
            let r = 2.2 * u
            let path = CGPath(roundedRect: CGRect(x: bodyX, y: bodyY, width: bodyW, height: bodyH), cornerWidth: r, cornerHeight: r, transform: nil)
            c.addPath(path); c.fillPath()
        }

        // Bracitos: en «te necesito» se encoge de hombros (suben)
        let shrug: CGFloat = mood == .waiting ? (fmod(t, 1.6) < 0.8 ? -1.6 * u : 0) : 0
        c.setFillColor(pal.body)
        c.fill(CGRect(x: bodyX - 1.1 * u, y: bodyY + 5.2 * u + shrug, width: 1.4 * u, height: 2.6 * u))
        c.fill(CGRect(x: bodyX + bodyW - 0.3 * u, y: bodyY + 5.2 * u + shrug, width: 1.4 * u, height: 2.6 * u))

        // Mejillas
        c.setFillColor(pal.cheek)
        c.fill(CGRect(x: bodyX + 1.1 * u, y: bodyY + 5.6 * u, width: 1.6 * u, height: 1.1 * u))
        c.fill(CGRect(x: bodyX + bodyW - 2.7 * u, y: bodyY + 5.6 * u, width: 1.6 * u, height: 1.1 * u))

        // Ojos
        let blinkPhase = fmod(t, 3.7)
        let blinking = (mood == .idle || mood == .waiting) && blinkPhase > 3.55
        let eyeY = bodyY + 3.4 * u
        let eyeW = 1.5 * u
        c.setFillColor(pal.eye)
        c.setStrokeColor(pal.eye)
        if mood == .done {
            c.setLineWidth(0.85 * u)
            c.setLineCap(.round)
            for ex in [bodyX + 2.6 * u, bodyX + bodyW - 4.1 * u] {
                c.beginPath()
                c.move(to: CGPoint(x: ex, y: eyeY + 1.3 * u))
                c.addLine(to: CGPoint(x: ex + 0.75 * u, y: eyeY + 0.2 * u))
                c.addLine(to: CGPoint(x: ex + 1.5 * u, y: eyeY + 1.3 * u))
                c.strokePath()
            }
        } else {
            let eyeH = blinking ? 0.25 * u : 1.9 * u
            let lookDown: CGFloat = mood == .waiting ? 0.4 * u : 0
            c.fill(CGRect(x: bodyX + 2.6 * u, y: eyeY + lookDown + (1.9 * u - eyeH) / 2, width: eyeW, height: eyeH))
            c.fill(CGRect(x: bodyX + bodyW - 4.1 * u, y: eyeY + lookDown + (1.9 * u - eyeH) / 2, width: eyeW, height: eyeH))
        }

        // Boca
        c.setStrokeColor(pal.eye)
        c.setLineWidth(0.7 * u)
        c.setLineCap(.round)
        let mouthY = bodyY + 6.4 * u
        c.beginPath()
        switch mood {
        case .done:
            c.move(to: CGPoint(x: cx - 1.4 * u, y: mouthY))
            c.addQuadCurve(to: CGPoint(x: cx + 1.4 * u, y: mouthY), control: CGPoint(x: cx, y: mouthY + 1.6 * u))
        case .waiting:
            c.addEllipse(in: CGRect(x: cx - 0.65 * u, y: mouthY, width: 1.3 * u, height: 1.3 * u))
        default:
            c.move(to: CGPoint(x: cx - 1.1 * u, y: mouthY + 0.4 * u))
            c.addQuadCurve(to: CGPoint(x: cx + 1.1 * u, y: mouthY + 0.4 * u), control: CGPoint(x: cx, y: mouthY + 1.1 * u))
        }
        c.strokePath()

        // Rasgo distintivo de cada mascota
        switch pet {
        case .muse:
            let sparkScale = 1 + 0.25 * CGFloat(sin(t * (mood == .working ? 9 : 3)))
            drawSpark(c, center: CGPoint(x: bodyX + bodyW + 0.6 * u, y: bodyY - 0.4 * u), size: 2.6 * u * sparkScale, pal: pal)
        case .claude:
            drawAsterisk(c, center: CGPoint(x: cx, y: bodyY + 0.7 * u), radius: 1.6 * u, t: t, pal: pal)
        case .codex:
            drawSwirl(c, center: CGPoint(x: cx, y: bodyY + 0.9 * u), radius: 1.5 * u, t: t, pal: pal)
        case .cursor:
            break // el cubo ya es su rasgo
        }

        // Extras por estado
        switch mood {
        case .working:
            let active = Int(t * 3) % 3
            for i in 0..<3 {
                let a: CGFloat = i == active ? 1 : 0.35
                c.setFillColor(pal.accent.copy(alpha: a)!)
                let d = (i == active ? 1.5 : 1.1) * u
                c.fillEllipse(in: CGRect(x: rect.maxX - 6.5 * u + CGFloat(i) * 2.1 * u, y: ground - 4.5 * u - d / 2, width: d, height: d))
            }
        case .waiting:
            drawQuestion(c, origin: CGPoint(x: rect.maxX - 6 * u, y: rect.minY + 0.4 * u), u: u * 0.62, t: t)
        default:
            break
        }
    }

    /// Cuerpo de Cursor: un cubo con cara frontal, superior y lateral.
    private static func drawCubeBody(_ c: CGContext, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, u: CGFloat, pal: Palette) {
        let d = 1.6 * u  // profundidad del cubo
        // Cara superior
        c.setFillColor(pal.accent)
        c.beginPath()
        c.move(to: CGPoint(x: x, y: y + d))
        c.addLine(to: CGPoint(x: x + d, y: y))
        c.addLine(to: CGPoint(x: x + w, y: y))
        c.addLine(to: CGPoint(x: x + w - d, y: y + d))
        c.closePath(); c.fillPath()
        // Cara lateral derecha
        c.setFillColor(pal.shade)
        c.beginPath()
        c.move(to: CGPoint(x: x + w - d, y: y + d))
        c.addLine(to: CGPoint(x: x + w, y: y))
        c.addLine(to: CGPoint(x: x + w, y: y + h - d))
        c.addLine(to: CGPoint(x: x + w - d, y: y + h))
        c.closePath(); c.fillPath()
        // Cara frontal
        c.setFillColor(pal.body)
        c.fill(CGRect(x: x, y: y + d, width: w - d, height: h - d))
    }

    private static func drawSpark(_ c: CGContext, center: CGPoint, size: CGFloat, pal: Palette) {
        c.setFillColor(pal.accent)
        let w = size * 0.34
        c.fill(CGRect(x: center.x - w / 2, y: center.y - size / 2, width: w, height: size))
        c.fill(CGRect(x: center.x - size / 2, y: center.y - w / 2, width: size, height: w))
        c.setFillColor(C.sparkGold)
        c.fill(CGRect(x: center.x - w / 2, y: center.y - w / 2, width: w, height: w))
    }

    /// Asterisco de Claude: seis rayos que giran despacio.
    private static func drawAsterisk(_ c: CGContext, center: CGPoint, radius: CGFloat, t: Double, pal: Palette) {
        c.setStrokeColor(pal.accent)
        c.setLineWidth(radius * 0.34)
        c.setLineCap(.round)
        let base = CGFloat(t * 0.7)
        for i in 0..<6 {
            let a = base + CGFloat(i) * (.pi / 3)
            c.beginPath()
            c.move(to: CGPoint(x: center.x - cos(a) * radius, y: center.y - sin(a) * radius))
            c.addLine(to: CGPoint(x: center.x + cos(a) * radius, y: center.y + sin(a) * radius))
            c.strokePath()
        }
    }

    /// Remolino de Codex: tres arcos que giran despacio.
    private static func drawSwirl(_ c: CGContext, center: CGPoint, radius: CGFloat, t: Double, pal: Palette) {
        c.setStrokeColor(pal.accent)
        c.setLineWidth(radius * 0.42)
        c.setLineCap(.round)
        let base = CGFloat(t * 0.9)
        for i in 0..<3 {
            let start = base + CGFloat(i) * (2 * .pi / 3)
            c.beginPath()
            c.addArc(center: center, radius: radius, startAngle: start, endAngle: start + 1.5, clockwise: false)
            c.strokePath()
        }
    }

    private static let questionGlyph = [
        ".###.",
        "#...#",
        "....#",
        "..##.",
        "..#..",
        ".....",
        "..#..",
    ]

    private static func drawQuestion(_ c: CGContext, origin: CGPoint, u: CGFloat, t: Double) {
        let hop = CGFloat(abs(sin(t * .pi / 0.8))) * 0.5 * u
        c.setFillColor(C.sparkGold)
        var rects: [CGRect] = []
        for (row, line) in questionGlyph.enumerated() {
            for (col, ch) in line.enumerated() where ch == "#" {
                rects.append(CGRect(x: origin.x + CGFloat(col) * u, y: origin.y + CGFloat(row) * u - hop, width: u, height: u))
            }
        }
        c.beginPath(); c.addRects(rects); c.fillPath()
    }

    private static func drawConfetti(_ c: CGContext, rect: CGRect, t: Double, u: CGFloat) {
        var rng = LCG(7)
        for i in 0..<16 {
            let x0 = rng.next(), speed = 0.25 + rng.next() * 0.35, phase = rng.next()
            let prog = fmod(t * speed + phase, 1)
            let x = rect.minX + CGFloat(x0) * rect.width + CGFloat(sin((t + Double(i)) * 3)) * 0.4 * u
            let y = rect.minY + CGFloat(prog) * rect.height
            c.setFillColor(C.confetti[i % C.confetti.count])
            let s = 0.85 * u
            c.fill(CGRect(x: x, y: y, width: s, height: s))
        }
    }

    /// Escena completa para la barra ancha: mascota + título + subtítulo.
    static func drawScene(_ c: CGContext, bounds: CGRect, scene: Scene, compact: Bool) {
        if compact {
            drawMascot(c, rect: bounds.insetBy(dx: 1, dy: 1), pet: scene.pet, mood: scene.mood, t: scene.t)
            return
        }
        let mascotW: CGFloat = 62
        drawMascot(c, rect: CGRect(x: bounds.minX + 4, y: bounds.minY, width: mascotW, height: bounds.height), pet: scene.pet, mood: scene.mood, t: scene.t)
        if !scene.details.isEmpty {
            // Vista de detalles (mantener presionado): hasta 3 líneas pequeñas.
            let para = NSMutableParagraphStyle()
            para.lineBreakMode = .byTruncatingTail
            let lines = Array(scene.details.prefix(4))
            let lineH: CGFloat = min(10, bounds.height / CGFloat(max(1, lines.count)))
            var ly = bounds.midY - (lineH * CGFloat(lines.count)) / 2
            for (i, line) in lines.enumerated() {
                let s = NSAttributedString(string: line, attributes: [
                    .paragraphStyle: para,
                    .font: NSFont.systemFont(ofSize: lines.count > 3 ? 8 : 9, weight: i == 0 ? .semibold : .regular),
                    .foregroundColor: i == 0 ? NSColor.white : NSColor(white: 1, alpha: 0.7),
                ])
                s.draw(with: NSRect(x: bounds.minX + mascotW + 14, y: ly, width: bounds.width - mascotW - 20, height: lineH),
                       options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
                ly += lineH
            }
            return
        }
        let title = NSAttributedString(string: scene.title, attributes: [
            .font: NSFont.systemFont(ofSize: 14, weight: .semibold),
            .foregroundColor: NSColor.white,
        ])
        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byTruncatingTail
        let sub = NSAttributedString(string: scene.subtitle, attributes: [
            .paragraphStyle: para,
            .font: NSFont.systemFont(ofSize: 12, weight: .regular),
            .foregroundColor: NSColor(white: 1, alpha: 0.62),
        ])
        let th = title.size().height
        let y = bounds.midY - th / 2
        let x = bounds.minX + mascotW + 14
        title.draw(at: NSPoint(x: x, y: y))
        let subX = x + title.size().width + 10
        sub.draw(with: NSRect(x: subX, y: y + (th - sub.size().height) / 2 + 0.5, width: max(0, bounds.maxX - 6 - subX), height: sub.size().height),
                 options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }
}
