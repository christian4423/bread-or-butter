//
//  FuelBar.swift
//  burnzone-ui Watch App
//
//  The fat/carb ratio drawn as one fused object: a stick of butter on the
//  left and a French baguette on the right, split by a sliding divider that
//  sits exactly at the fat-vs-carb boundary.
//
//  `FuelGauge` wraps the bar with headroom above so a live garnish can play:
//  wavy steam rises off the baguette when carbs are high, and butter melts and
//  drips down the butter when fat is high.
//

import SwiftUI

private extension Color {
    static let butterFill = Color(red: 0.961, green: 0.851, blue: 0.502)
    static let butterStroke = Color(red: 0.875, green: 0.655, blue: 0.157)
    static let butterHighlight = Color(red: 0.984, green: 0.937, blue: 0.737)
    static let breadFill = Color(red: 0.953, green: 0.745, blue: 0.475)
    static let breadStroke = Color(red: 0.855, green: 0.518, blue: 0.125)
    static let breadScore = Color(red: 0.769, green: 0.439, blue: 0.102)
}

/// A stick of butter drawn to fill its bounds.
private struct ButterIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let lw = h * 0.08

            let stick = CGRect(x: w * 0.02, y: h * 0.24, width: w * 0.96, height: h * 0.52)
            let stickPath = Path(roundedRect: stick, cornerRadius: h * 0.11)
            ctx.fill(stickPath, with: .color(.butterFill))
            ctx.stroke(stickPath, with: .color(.butterStroke), lineWidth: lw)

            let hi = Path(roundedRect: CGRect(x: w * 0.05, y: h * 0.31, width: w * 0.90, height: h * 0.15),
                          cornerRadius: h * 0.075)
            ctx.fill(hi, with: .color(.butterHighlight))

            for fx in stride(from: 0.12, through: 0.88, by: 0.12) {
                var tick = Path()
                tick.move(to: CGPoint(x: w * fx, y: h * 0.30))
                tick.addLine(to: CGPoint(x: w * fx, y: h * 0.44))
                ctx.stroke(tick, with: .color(.butterStroke), lineWidth: h * 0.045)
            }
        }
    }
}

/// A French baguette drawn to fill its bounds.
private struct BaguetteIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let lw = h * 0.08

            let loaf = CGRect(x: w * 0.01, y: h * 0.22, width: w * 0.98, height: h * 0.56)
            let body = Path(roundedRect: loaf, cornerRadius: h * 0.28)
            ctx.fill(body, with: .color(.breadFill))
            ctx.stroke(body, with: .color(.breadStroke),
                       style: StrokeStyle(lineWidth: lw, lineJoin: .round))

            for sx in stride(from: 0.40, through: 0.82, by: 0.14) {
                var slash = Path()
                slash.move(to: CGPoint(x: w * sx, y: h * 0.54))
                slash.addLine(to: CGPoint(x: w * (sx + 0.05), y: h * 0.30))
                ctx.stroke(slash, with: .color(.breadScore),
                           style: StrokeStyle(lineWidth: h * 0.06, lineCap: .round))
            }
        }
    }
}

/// The butter/baguette bar, drawn to fill its bounds. No garnish — that lives in
/// `FuelGauge` so it can extend into the headroom above the bar.
struct FuelRatioBar: View {
    var fatFraction: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let seam = w * min(max(fatFraction, 0), 1)

            ZStack(alignment: .leading) {
                ButterIcon()
                    .mask(alignment: .leading) { Rectangle().frame(width: seam) }

                BaguetteIcon()
                    .mask(alignment: .trailing) { Rectangle().frame(width: max(0, w - seam)) }

                Capsule()
                    .fill(Color(white: 0.96))
                    .frame(width: max(6, w * 0.035), height: h * 0.94)
                    .position(x: seam, y: h / 2)
            }
        }
    }
}

/// Steam (over the baguette, grows with carbs) + butter drips (over the butter,
/// grow with fat). Drawn across the full gauge; `barTop`/`barHeight` locate the
/// bar band so steam can rise into the headroom above it.
private struct Garnish: View {
    var fatFraction: Double
    var barTop: CGFloat
    var barHeight: CGFloat

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let w = size.width
                let seam = w * min(max(fatFraction, 0), 1)
                let carb = 1 - fatFraction

                // Wavy steam rising off the baguette into the headroom above.
                // Only steam once carbs are the majority (>50%), ramping up as
                // they dominate — mirrors the butter drips below.
                let steamAlpha = smoothstep(0.50, 0.85, carb)
                if steamAlpha > 0.02 {
                    let x0 = seam, bw = w - seam
                    let breadTop = barTop + barHeight * 0.18
                    let xs = [0.34, 0.55, 0.76]
                    for i in 0..<3 {
                        let phase = ((t / 2.6) + Double(i) * 0.33).truncatingRemainder(dividingBy: 1)
                        let baseX = x0 + bw * xs[i]
                        let yBottom = breadTop * (1 - phase)
                        let len = (barTop + barHeight * 0.18) * 0.55
                        let amp = bw * 0.03
                        let a = steamAlpha * sin(phase * .pi) * 0.8
                        var wisp = Path()
                        let steps = 16
                        for s in 0...steps {
                            let f = Double(s) / Double(steps)
                            let yy = yBottom - f * len
                            let xx = baseX + amp * sin(f * 3.4 * .pi + t * 2.2 + Double(i))
                            let p = CGPoint(x: xx, y: yy)
                            if s == 0 { wisp.move(to: p) } else { wisp.addLine(to: p) }
                        }
                        // Soft shadow (scaled to the wisp's own opacity) so the
                        // white steam stays legible on a light background.
                        var wispCtx = ctx
                        wispCtx.addFilter(.shadow(color: .black.opacity(a * 0.7),
                                                  radius: barHeight * 0.05, x: 0, y: barHeight * 0.015))
                        wispCtx.stroke(wisp, with: .color(.white.opacity(a)),
                                       style: StrokeStyle(lineWidth: barHeight * 0.05, lineCap: .round, lineJoin: .round))
                    }
                }

                // Butter melting and dripping, within the bar band.
                // Only drip once fat is the majority (>50%), ramping up as it
                // dominates — mirrors the steam above.
                let dripAlpha = smoothstep(0.50, 0.85, fatFraction)
                if dripAlpha > 0.02 && seam > w * 0.08 {
                    let xs = [0.28, 0.55, 0.78]
                    for i in 0..<3 {
                        let phase = ((t / 2.1) + Double(i) * 0.4).truncatingRemainder(dividingBy: 1)
                        let x = seam * xs[i]
                        let yStart = barTop + barHeight * 0.56
                        let yEnd = barTop + barHeight * 0.96
                        let y = yStart + phase * (yEnd - yStart)
                        let rw = barHeight * 0.06
                        let rh = barHeight * (0.09 + 0.04 * phase)
                        let a = dripAlpha * min(1, phase * 5) * (1 - smoothstep(0.75, 1, phase))
                        let drop = Path(ellipseIn: CGRect(x: x - rw, y: y - rh, width: rw * 2, height: rh * 2))
                        ctx.fill(drop, with: .color(.butterStroke.opacity(a)))
                    }
                }
            }
        }
    }
}

/// The bar plus headroom for the live garnish. Give it a frame taller than a
/// bare bar (roughly bar height ÷ 0.6) so steam has room to rise.
struct FuelGauge: View {
    var fatFraction: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let steamRoom = h * 0.40
            let barH = h - steamRoom

            ZStack {
                FuelRatioBar(fatFraction: fatFraction)
                    .frame(width: w, height: barH)
                    .position(x: w / 2, y: steamRoom + barH / 2)

                Garnish(fatFraction: fatFraction, barTop: steamRoom, barHeight: barH)
                    .frame(width: w, height: h)
            }
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        FuelGauge(fatFraction: 0.9).frame(height: 96)
        FuelGauge(fatFraction: 0.5).frame(height: 96)
        FuelGauge(fatFraction: 0.1).frame(height: 96)
    }
    .padding()
}
