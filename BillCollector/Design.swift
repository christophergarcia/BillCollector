import SwiftUI

enum Palette {
    static let ink = Color(light: 0x211F38, dark: 0xF3F1FD)
    static let muted = Color(light: 0x635F78, dark: 0xB3AEC7)
    static let violet = Color(light: 0x6450AD, dark: 0xBAAAFF)
    static let teal = Color(light: 0x176D65, dark: 0x80DBCF)
    static let coral = Color(light: 0xA5483F, dark: 0xFFAB9A)
    static let paper = Color(light: 0xF6F5FA, dark: 0x141321)
    static let panel = Color(light: 0xFEFDFF, dark: 0x211F31)
    static let rule = Color(light: 0xE2DFEA, dark: 0x39364C)
    static let lilac = Color(red: 0.80, green: 0.75, blue: 1)
}

private extension Color {
    init(light: Int, dark: Int) {
        self.init(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((rgb >> 16) & 255) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }
}

struct LabelCaps: ViewModifier {
    func body(content: Content) -> some View {
        content.font(.caption2.weight(.bold)).tracking(1.5).textCase(.uppercase)
    }
}

struct LedgerBackground: View {
    var body: some View {
        ZStack(alignment: .topTrailing) {
            Palette.paper
            RadialGradient(colors: [Palette.lilac.opacity(0.28), .clear], center: .topTrailing,
                           startRadius: 0, endRadius: 450)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The original app's envelope and banknote, redrawn at any display size.
struct EnvelopeMark: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 64, y: size.height / 64)
            func polygon(_ points: [CGPoint], _ color: Color) {
                var path = Path()
                path.addLines(points)
                path.closeSubpath()
                context.fill(path, with: .color(color))
            }
            func p(_ x: Int, _ y: Int) -> CGPoint { CGPoint(x: x, y: y) }
            polygon([p(8,29), p(32,10), p(56,29), p(56,51), p(8,51)], .init(white: 0.37))
            let slip = Path(roundedRect: CGRect(x: 21, y: 7, width: 23, height: 36), cornerRadius: 3)
            context.fill(slip, with: .linearGradient(Gradient(colors: [.mint, .cyan]), startPoint: p(21,7), endPoint: p(44,43)))
            context.fill(Path(ellipseIn: CGRect(x: 27, y: 15, width: 11, height: 11)), with: .color(.white.opacity(0.62)))
            polygon([p(8,28), p(32,44), p(56,28), p(56,51), p(8,51)], Color(red: 0.71, green: 0.66, blue: 0.98))
            polygon([p(8,51), p(28,34), p(32,37), p(36,34), p(56,51)], .white)
        }
        .accessibilityHidden(true)
    }
}

private struct ReceiptSlip: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var path = Path()
        path.move(to: .init(x: 0, y: h - 5))
        path.addLine(to: .init(x: 0, y: 5))
        path.addQuadCurve(to: .init(x: 5, y: 0), control: .zero)
        path.addLine(to: .init(x: w - 5, y: 0))
        path.addQuadCurve(to: .init(x: w, y: 5), control: .init(x: w, y: 0))
        for index in 0...8 {
            path.addLine(to: .init(x: w - w * CGFloat(index) / 8, y: h - (index.isMultiple(of: 2) ? 5 : 0)))
        }
        path.closeSubpath()
        return path
    }
}

struct ReceiptIllustration: View {
    var body: some View {
        ZStack {
            ReceiptSlip()
                .fill(Palette.lilac.gradient)
                .rotationEffect(.degrees(-18)).offset(x: -12, y: -1)
            ReceiptSlip()
                .fill(LinearGradient(colors: [.white, Color(red: 0.86, green: 0.88, blue: 1)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay { ReceiptSlip().stroke(.indigo.opacity(0.15), lineWidth: 1) }
                .overlay(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 5) {
                        Capsule().fill(.indigo.opacity(0.6)).frame(width: 15, height: 4)
                        Capsule().fill(.indigo.opacity(0.22)).frame(width: 27, height: 3)
                        Capsule().fill(.indigo.opacity(0.22)).frame(width: 21, height: 3)
                    }.padding(10)
                }
                .rotationEffect(.degrees(10))
            Image(systemName: "checkmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color(red: 0.09, green: 0.33, blue: 0.29))
                .frame(width: 27, height: 27)
                .background(.mint.gradient, in: Circle())
                .overlay { Circle().stroke(.white.opacity(0.8), lineWidth: 1) }
                .offset(x: 23, y: 14)
        }
        .frame(width: 47, height: 57)
        .shadow(color: .indigo.opacity(0.13), radius: 5, y: 3)
        .accessibilityHidden(true)
    }
}
