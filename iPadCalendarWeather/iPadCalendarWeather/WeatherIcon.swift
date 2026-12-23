import SwiftUI

/// 红色细线描天气图标，与参考图风格一致
struct WeatherGlyph: View {
    let kind: String

    var body: some View {
        ZStack {
            switch kind {
            case "sun":     sunView
            case "partly":  partlyView
            case "cloud":   cloudView
            case "rain":    rainView
            case "snow":    snowView
            case "thunder": thunderView
            case "fog":     fogView
            default:        cloudView
            }
        }
        .frame(width: 64, height: 64)
        .scaledToFit()
    }

    // MARK: - 基础图形

    private func stroke(_ path: Path, width: CGFloat = 2.6) -> some View {
        path.stroke(Color.appRed, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private var cloudPath: Path {
        Path { p in
            p.move(to: CGPoint(x: 18, y: 44))
            p.addLine(to: CGPoint(x: 46, y: 44))
            p.addCurve(to: CGPoint(x: 47, y: 26),
                       control1: CGPoint(x: 52, y: 42),
                       control2: CGPoint(x: 52, y: 28))
            p.addCurve(to: CGPoint(x: 22, y: 23),
                       control1: CGPoint(x: 41, y: 16),
                       control2: CGPoint(x: 27, y: 16))
            p.addCurve(to: CGPoint(x: 18, y: 44),
                       control1: CGPoint(x: 11, y: 24),
                       control2: CGPoint(x: 11, y: 40))
        }
    }

    private var smallCloudPath: Path {
        Path { p in
            p.move(to: CGPoint(x: 20, y: 39))
            p.addLine(to: CGPoint(x: 44, y: 39))
            p.addCurve(to: CGPoint(x: 45, y: 24),
                       control1: CGPoint(x: 49, y: 37),
                       control2: CGPoint(x: 49, y: 26))
            p.addCurve(to: CGPoint(x: 23, y: 21),
                       control1: CGPoint(x: 40, y: 15),
                       control2: CGPoint(x: 28, y: 15))
            p.addCurve(to: CGPoint(x: 20, y: 39),
                       control1: CGPoint(x: 14, y: 22),
                       control2: CGPoint(x: 14, y: 36))
        }
    }

    private func sunRays(cx: CGFloat, cy: CGFloat, r1: CGFloat, r2: CGFloat) -> Path {
        Path { p in
            for i in 0..<8 {
                let a = Double(i) * .pi / 4
                p.move(to: CGPoint(x: cx + r1 * CGFloat(cos(a)), y: cy + r1 * CGFloat(sin(a))))
                p.addLine(to: CGPoint(x: cx + r2 * CGFloat(cos(a)), y: cy + r2 * CGFloat(sin(a))))
            }
        }
    }

    private var sunCircle: Path {
        Path { p in p.addEllipse(in: CGRect(x: 22, y: 22, width: 20, height: 20)) }
    }

    private var smallSunCircle: Path {
        Path { p in p.addEllipse(in: CGRect(x: 18, y: 16, width: 14, height: 14)) }
    }

    // MARK: - 组合视图

    private var sunView: some View {
        ZStack {
            stroke(sunCircle)
            stroke(sunRays(cx: 32, cy: 32, r1: 15, r2: 20))
        }
    }

    private var partlyView: some View {
        ZStack {
            stroke(smallSunCircle)
            stroke(sunRays(cx: 25, cy: 23, r1: 10, r2: 13))
            smallCloudPath.fill(Color.appCard)
            stroke(smallCloudPath)
        }
    }

    private var cloudView: some View {
        stroke(cloudPath)
    }

    private var rainView: some View {
        ZStack {
            stroke(cloudPath)
            stroke(Path { p in
                p.move(to: CGPoint(x: 23, y: 50)); p.addLine(to: CGPoint(x: 21, y: 56))
                p.move(to: CGPoint(x: 33, y: 50)); p.addLine(to: CGPoint(x: 31, y: 56))
                p.move(to: CGPoint(x: 43, y: 50)); p.addLine(to: CGPoint(x: 41, y: 56))
            })
        }
    }

    private var snowView: some View {
        ZStack {
            stroke(cloudPath)
            stroke(Path { p in
                for x in [24.0, 33.0, 42.0] {
                    p.move(to: CGPoint(x: x - 2, y: 51)); p.addLine(to: CGPoint(x: x + 2, y: 55))
                    p.move(to: CGPoint(x: x + 2, y: 51)); p.addLine(to: CGPoint(x: x - 2, y: 55))
                }
            }, width: 2.0)
        }
    }

    private var thunderView: some View {
        ZStack {
            stroke(cloudPath)
            stroke(Path { p in
                p.move(to: CGPoint(x: 34, y: 47))
                p.addLine(to: CGPoint(x: 28, y: 56))
                p.addLine(to: CGPoint(x: 33, y: 56))
                p.addLine(to: CGPoint(x: 30, y: 64))
                p.addLine(to: CGPoint(x: 39, y: 53))
                p.addLine(to: CGPoint(x: 34, y: 53))
                p.closeSubpath()
            }, width: 2.2)
        }
    }

    private var fogView: some View {
        ZStack {
            stroke(smallCloudPath)
            stroke(Path { p in
                p.move(to: CGPoint(x: 16, y: 47)); p.addLine(to: CGPoint(x: 48, y: 47))
                p.move(to: CGPoint(x: 20, y: 54)); p.addLine(to: CGPoint(x: 44, y: 54))
            })
        }
    }
}
