import SwiftUI

/// The Kernel mark, the same numbers as brand/mark.svg in its 1024 box: an open book with the voice cut out of it.
/// `voice` runs 0 to 1: at 0 the page is blank, then the five bars rise left to right, each a little past its height and back.
struct MarkShape: Shape {
    var voice: CGFloat = 1
    var animatableData: CGFloat { get { voice } set { voice = newValue } }

    private static let bars: [(x: CGFloat, y: CGFloat, height: CGFloat)] =
        [(304.7, 484.7, 100), (408.4, 499.3, 209.1), (512, 532, 309.1), (615.6, 499.3, 227.3), (719.3, 484.7, 127.3)]
    private static let barWidth: CGFloat = 54.5

    /// One bar's height at t: 0 at 0, exactly 1 at 1, a seventh over on the way.
    private static func rise(_ t: CGFloat) -> CGFloat {
        let t = min(1, max(0, t))
        return 1 - cos(t * .pi * 1.5) * exp(-3 * t)
    }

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
        for (i, bar) in Self.bars.enumerated() {
            let h = bar.height * Self.rise((voice - CGFloat(i) * 0.1) / 0.6)
            guard h > 1 else { continue }
            let round = min(h, Self.barWidth) / 2
            p.addRoundedRect(in: CGRect(x: bar.x - Self.barWidth / 2, y: bar.y - h / 2, width: Self.barWidth, height: h),
                             cornerSize: CGSize(width: round, height: round))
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

/// Cold-launch splash: the book opens from its spine over a warm glow, its five bars rise left to right like a voice
/// starting, the name comes up under it, then it all lifts away and `onFinished` runs. A second and a half.
/// Reduce Motion: the finished mark and name appear at once, hold, and fade.
struct SplashView: View {
    var onFinished: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var open: CGFloat = 0
    @State private var voice: CGFloat = 0
    @State private var named = false
    @State private var leaving = false
    @AppStorage("spine-theme") private var theme: String = "system"
    @Environment(\.colorScheme) private var device

    var body: some View {
        GeometryReader { geo in
            let side = min(min(geo.size.width, geo.size.height) * 0.62, 280)
            ZStack {
                RadialGradient(colors: [amber.opacity(0.22), amber.opacity(0)], center: .center, startRadius: 0, endRadius: side)
                    .frame(width: side * 2, height: side * 2).opacity(open)
                KernelMark(side: side, voice: voice)
                    .scaleEffect(x: 0.04 + 0.96 * open, y: 0.9 + 0.1 * open)
                    .opacity(open == 0 ? 0 : 1)
                Text(verbatim: "Kernel").font(.custom("KernelSans-Bold", fixedSize: side * 0.15))
                    .opacity(named ? 1 : 0).offset(y: side * 0.42 + (named ? 0 : 10))
            }
            .scaleEffect(leaving && !reduceMotion ? 1.12 : 1)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(Self.background.ignoresSafeArea())
        // preferredColorScheme reaches the window a beat late, so a dark theme on a light phone showed the
        // splash white; set here, it applies from the first frame.
        .environment(\.colorScheme, scheme(for: theme) ?? device)
        .opacity(leaving ? 0 : 1)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
        _ = kernelFontsRegistered
        func wait(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }
        if reduceMotion {
            open = 1; voice = 1; named = true
            await wait(1000)
        } else {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) { open = 1 }
            await wait(260)
            withAnimation(.linear(duration: 0.75)) { voice = 1 }   // the bars carry their own easing
            await wait(280)
            withAnimation(.easeOut(duration: 0.4)) { named = true }
            await wait(660)
        }
        withAnimation(.easeIn(duration: 0.3)) { leaving = true }
        await wait(300)
        onFinished()
    }
}
