import SwiftUI

// The account picture, split out of AccountView.swift.

/// 8-bit book avatar: one of three 16x16 sprites in house colours. Same templates and output as
/// avatarSVG in profile.html. With `seed` (the email) it is the same book every time: the default.
enum AvatarArt {
    static let books: [[String]] = [
            ["................", "...DCCCCCCCCCC..", "...DCCCCCCCCCCP.", "...DCCCCCCCCCCP.", "...DCCTTTTTTCCP.", "...DCCTTTTTTCCP.", "...DCCCCCCCCCCP.", "...DCCCCTTCCCCP.", "...DCCCCCCCCCCP.", "...DCCCCCCCCCCP.", "...DCCCCCCCCCCP.", "...DCCCCCCCCCCP.", "...DCCCCCCCCCCP.", "...DDDDDDDDDDDP.", "....PPPPPPPPPPP.", "................"],
            ["................", "................", "................", "...DCCCCCCCCCD..", "...DCTTTTTTTCD..", "...DCCCCCCCCCD..", ".....FEEEEEEEEEF", ".....FETTTTTTTEF", ".....FEEEEEEEEEF", ".HGGGGGGGGGGGH..", ".HGTTTTTTTTTGH..", ".HGGGGGGGGGGGH..", "..HGGGGGGGGGGGH.", "..HGTTTTTTTTTGH.", "..HGGGGGGGGGGGH.", "................"],
            ["................", "................", "................", "..PPPPP..PPPPP..", ".PPPPPPDDPPPPPP.", ".PLLLLPDDPLLLLP.", ".PPPPPPDDPPPPPP.", ".PLLLPPDDPPLLLP.", ".PPPPPPDDPPPPPP.", ".PLLLLPDDPLLLLP.", ".PPPPPPDDPPPPPP.", ".PLLLPPDDPPLLLP.", "CCCCCCCDDCCCCCCC", ".CCCCCCCCCCCCCC.", "................", "................"]
        ]
    static func svg(seed: String? = nil) -> String {
        var h: UInt32 = 2166136261
        if let seed { for c in seed.utf16 { h = (h ^ UInt32(c)) &* 16777619 } }
        func rand() -> Double {
            guard seed != nil else { return Double.random(in: 0..<1) }
            h = (h ^ (h >> 15)) &* 2246822507; return Double(h % 10007) / 10007
        }
        func pick<T>(_ a: [T]) -> T { a[Int(rand() * Double(a.count))] }
        let covers = [["#c0392b", "#7f1d1d"], ["#1d3557", "#0f1d33"], ["#2d6a4f", "#1b4332"], ["#a56200", "#6b3f00"], ["#222222", "#000000"], ["#b5502c", "#7a3519"]]
        let rows = pick(books), c = pick(covers), e = pick(covers), g = pick(covers)
        let fill: [Character: String] = ["C": c[0], "D": c[1], "E": e[0], "F": e[1], "G": g[0], "H": g[1], "P": "#f4ecd8", "T": "#f5e6b8", "L": "#b9ad94"]
        var rects = ""
        for (y, row) in rows.enumerated() { for (x, k) in row.enumerated() { if let f = fill[k] { rects += "<rect x=\"\(x * 4)\" y=\"\(y * 4)\" width=\"4\" height=\"4\" fill=\"\(f)\"/>" } } }
        let ground = pick(["#f4f1ea", "#fdf6e3", "#eef2f0", "#f6efe9", "#1c1c1e"])
        return "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 64 64\" shape-rendering=\"crispEdges\"><rect width=\"64\" height=\"64\" fill=\"\(ground)\"/>\(rects)</svg>"
    }
}

/// Draws the avatar SVG natively (rects only, no SVG renderer needed); initial when there is none.
struct AvatarView: View {
    let svg: String?
    let initial: String
    var photo: String? = nil   // linked Goodreads photo, then GitHub's; shown unless generated art was chosen

    var body: some View {
        ZStack {
            if let svg, let art = parse(svg) {
                Canvas { ctx, size in
                    let s = size.width / 64
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(art.bg))
                    for r in art.rects { ctx.fill(Path(CGRect(x: r.x * s, y: r.y * s, width: r.w * s, height: r.w * s)), with: .color(r.color)) }
                }
            } else if let photo, let url = URL(string: photo) {
                AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Color.secondary.opacity(0.15) }
            } else {
                Color.secondary.opacity(0.15)
                Text(initial.uppercased()).font(.kernel(.title2)).foregroundStyle(.secondary)
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(.quaternary))
    }

    private struct Art { var bg: Color; var rects: [(x: CGFloat, y: CGFloat, w: CGFloat, color: Color)] }
    private func parse(_ svg: String) -> Art? {
        let re = try! NSRegularExpression(pattern: #"<rect (?:x="(\d+)" y="(\d+)" )?width="(\d+)" height="(\d+)" fill="(#[0-9a-fA-F]+)""#)
        let ns = svg as NSString
        var art = Art(bg: .black, rects: [])
        for m in re.matches(in: svg, range: NSRange(location: 0, length: ns.length)) {
            let hex = ns.substring(with: m.range(at: 5))
            if m.range(at: 1).location == NSNotFound { art.bg = Color(hex: hex) }
            else { art.rects.append((CGFloat(Int(ns.substring(with: m.range(at: 1)))!), CGFloat(Int(ns.substring(with: m.range(at: 2)))!), CGFloat(Int(ns.substring(with: m.range(at: 3)))!), Color(hex: hex))) }
        }
        return art.rects.isEmpty ? nil : art
    }
}

private extension Color {
    init(hex: String) {
        var h = hex.dropFirst()
        if h.count == 3 { h = Substring(h.map { "\($0)\($0)" }.joined()) }
        let v = UInt64(h, radix: 16) ?? 0
        self.init(red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255)
    }
}
