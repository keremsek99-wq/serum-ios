import SwiftUI

/// Tahmini seviyenin gecmis ve gelecek egrisi. Gecmis duz, gelecek kesik cizgi; bugun parlak nokta.
/// Degerler 0...1 araligindadir ve esit araliklidir. Tibbi olcum degildir.
struct LevelCurveView: View {
    let samples: [Double]
    let nowIndex: Int
    var color: Color = Theme.accentFill

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                path(from: 0, to: nowIndex, in: size)
                    .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                path(from: nowIndex, to: samples.count - 1, in: size)
                    .stroke(Theme.muted, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round, dash: [2, 7]))
                if samples.indices.contains(nowIndex) {
                    let spot = point(nowIndex, in: size)
                    Rectangle()
                        .fill(Theme.line)
                        .frame(width: 1, height: size.height)
                        .position(x: spot.x, y: size.height / 2)
                    Circle()
                        .fill(color.opacity(0.25))
                        .frame(width: 26, height: 26)
                        .position(spot)
                    Circle()
                        .fill(color)
                        .frame(width: 14, height: 14)
                        .position(spot)
                }
            }
        }
    }

    private func point(_ index: Int, in size: CGSize) -> CGPoint {
        let count = max(samples.count - 1, 1)
        let x = size.width * CGFloat(index) / CGFloat(count)
        let inset: CGFloat = 13
        let usable = max(size.height - 2 * inset, 1)
        let value = min(1, max(0, samples[index]))
        return CGPoint(x: x, y: inset + usable * CGFloat(1 - value))
    }

    private func path(from start: Int, to end: Int, in size: CGSize) -> Path {
        var path = Path()
        guard !samples.isEmpty, start <= end, samples.indices.contains(start), samples.indices.contains(end) else { return path }
        path.move(to: point(start, in: size))
        if end > start {
            for index in (start + 1)...end {
                path.addLine(to: point(index, in: size))
            }
        }
        return path
    }
}
