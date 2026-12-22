import SwiftUI

/// The Kernel mark, the same numbers as brand/mark.svg in its 1024 box: an open book with the voice cut out of it.
/// `voice` is how tall the five bars stand, 0 (dots) to 1.
struct MarkShape: Shape {
    var voice: CGFloat = 1
    var animatableData: CGFloat { get { voice } set { voice = newValue } }

    private static let bars: [(x: CGFloat, y: CGFloat, height: CGFloat)] =
        [(304.7, 484.7, 100), (408.4, 499.3, 209.1), (512, 532, 309.1), (615.6, 499.3, 227.3), (719.3, 484.7, 127.3)]
    private static let barWidth: CGFloat = 54.5

    func path(in rect: CGRect) -> Path {
        var p = Path()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        p.move(to: pt(512, 361.1))
        p.addCurve(to: pt(233.8, 284.7), control1: pt(448.4, 293.8), control2: pt(319.3, 257.5))
        p.addQuadCurve(to: pt(192, 333.8), control: pt(192, 292))
        p.addLine(to: pt(192, 644.7))
        p.addQuadCurve(to: pt(237.5, 686.5), control: pt(192, 695.6))
        p.addCurve(to: pt(512, 762.9), control1: pt(319.3, 661.1), control2: pt(448.4, 695.6))
        p.addCurve(to: pt(786.5, 686.5), control1: pt(575.6, 695.6), control2: pt(704.7, 661.1))
        p.addQuadCurve(to: pt(832, 644.7), control: pt(832, 695.6))
        p.addLine(to: pt(832, 333.8))
        p.addQuadCurve(to: pt(790.2, 284.7), control: pt(832, 292))
        p.addCurve(to: pt(512, 361.1), control1: pt(704.7, 257.5), control2: pt(575.6, 293.8))
        p.closeSubpath()
        for bar in Self.bars {
            let h = max(Self.barWidth, bar.height * voice)
            p.addRoundedRect(in: CGRect(x: bar.x - Self.barWidth / 2, y: bar.y - h / 2, width: Self.barWidth, height: h),
                             cornerSize: CGSize(width: Self.barWidth / 2, height: Self.barWidth / 2))
        }
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width / 1024, y: rect.width / 1024))
    }
}

/// The mark at a fixed size. The splash drives `voice`; everywhere else shows it finished.
struct KernelMark: View {
    let side: CGFloat
    var voice: CGFloat = 1
    var color: Color = amber

    var body: some View {
        MarkShape(voice: voice)
            .fill(color, style: FillStyle(eoFill: true))
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }
}

/// Cold-launch splash: the book fades up, its five bars rise one breath like a voice starting, the mark holds,
/// then the whole thing fades out and `onFinished` runs.
/// Reduce Motion: the finished mark appears at once, holds, and fades.
struct SplashView: View {
    var onFinished: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var voice: CGFloat = 0
    @State private var fading = false
    @AppStorage("spine-theme") private var theme: String = "system"
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            KernelMark(side: min(min(geo.size.width, geo.size.height) * 0.8, 320), voice: voice)
                .opacity(shown ? 1 : 0)
                .scaleEffect(shown ? 1 : 0.94)
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(Self.background.ignoresSafeArea())
        // preferredColorScheme reaches the window a beat late, so a dark theme on a light phone showed the
        // splash white; set here, it applies from the first frame.
        .environment(\.colorScheme, theme == "dark" ? .dark : theme == "light" ? .light : scheme)
        .opacity(fading ? 0 : 1)
        .ignoresSafeArea()
        .task { await run() }
    }

    private static var background: Color {
        #if os(iOS)
        Color(uiColor: .systemBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }

    private func run() async {
        if reduceMotion {
            shown = true
            voice = 1
            try? await Task.sleep(for: .milliseconds(1000))
        } else {
            withAnimation(.easeOut(duration: 0.3)) { shown = true }
            try? await Task.sleep(for: .milliseconds(200))
            withAnimation(.spring(response: 0.45, dampingFraction: 0.5)) { voice = 1 }
            try? await Task.sleep(for: .milliseconds(800))   // hold until 1.0s, as before
        }
        withAnimation(.easeOut(duration: 0.35)) { fading = true }
        try? await Task.sleep(for: .milliseconds(350))
        onFinished()
    }
}
