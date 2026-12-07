import SwiftUI

enum Palette {
    static let brandBlue = Color(red: 40 / 255, green: 120 / 255, blue: 189 / 255)
    static let blue = Color(light: 0x005FB1, dark: 0x84C8FF)
    static let green = Color(light: 0x009245, dark: 0x69D78F)
    static let ink = Color(light: 0x192C3E, dark: 0xF0F6FA)
    static let muted = Color(light: 0x4F6475, dark: 0xB1C3D0)
    static let coral = Color(light: 0xA5483F, dark: 0xFFAB9A)
    static let paper = Color(light: 0xF5F9FC, dark: 0x101B24)
    static let panel = Color(light: 0xFFFFFF, dark: 0x1A2A37)
    static let rule = Color(light: 0xD9E4EC, dark: 0x354957)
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
            RadialGradient(colors: [Palette.brandBlue.opacity(0.12), .clear], center: .topTrailing,
                           startRadius: 0, endRadius: 450)
        }
        .ignoresSafeArea()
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
                .fill(Palette.brandBlue.gradient)
                .rotationEffect(.degrees(-18)).offset(x: -12, y: -1)
            ReceiptSlip()
                .fill(LinearGradient(colors: [.white, Palette.brandBlue.mix(with: .white, by: 0.84)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay { ReceiptSlip().stroke(Palette.brandBlue.opacity(0.15), lineWidth: 1) }
                .overlay(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 5) {
                        Capsule().fill(Palette.brandBlue.opacity(0.6)).frame(width: 15, height: 4)
                        Capsule().fill(Palette.brandBlue.opacity(0.22)).frame(width: 27, height: 3)
                        Capsule().fill(Palette.brandBlue.opacity(0.22)).frame(width: 21, height: 3)
                    }.padding(10)
                }
                .rotationEffect(.degrees(10))
            Image(systemName: "checkmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color(red: 0, green: 0.19, blue: 0.08))
                .frame(width: 27, height: 27)
                .background(Color(red: 57 / 255, green: 181 / 255, blue: 74 / 255).gradient, in: Circle())
                .overlay { Circle().stroke(.white.opacity(0.8), lineWidth: 1) }
                .offset(x: 23, y: 14)
        }
        .frame(width: 47, height: 57)
        .shadow(color: Palette.brandBlue.opacity(0.13), radius: 5, y: 3)
        .accessibilityHidden(true)
    }
}
