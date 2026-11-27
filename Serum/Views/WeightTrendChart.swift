import SwiftUI

/// Kilo noktalarini bir cizgiyle gosterir. Iki kayittan azsa cizilmez.
struct WeightTrendChart: View {
    let points: [WeightTrend.Point]

    var body: some View {
        let change = WeightTrend.netChange(points)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("KİLO")
                    .font(Theme.label(11))
                    .foregroundStyle(Theme.muted)
                Spacer()
                if let change {
                    Text(Weight.kg(change, signed: true))
                        .font(.system(size: 14, weight: .semibold))
                }
            }
            chart
                .frame(height: 110)
                .accessibilityLabel("Kilo grafiği")
                .accessibilityValue(change.map { Weight.kg($0, signed: true) } ?? "")
        }
    }

    private var chart: some View {
        Canvas { context, size in
            guard points.count >= 2 else { return }
            let values = points.map(\.kg)
            let low = values.min() ?? 0
            let high = values.max() ?? 0
            let span = max(high - low, 0.4)
            var path = Path()
            for (index, point) in points.enumerated() {
                let x = size.width * CGFloat(index) / CGFloat(points.count - 1)
                let y = size.height - 6 - CGFloat((point.kg - low) / span) * (size.height - 12)
                let spot = CGPoint(x: x, y: y)
                if index == 0 {
                    path.move(to: spot)
                } else {
                    path.addLine(to: spot)
                }
                context.fill(Path(ellipseIn: CGRect(x: spot.x - 3, y: spot.y - 3, width: 6, height: 6)), with: .color(Theme.accent))
            }
            context.stroke(path, with: .color(Theme.accent), lineWidth: 2)
        }
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
    }
}
