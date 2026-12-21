import SwiftUI

// Power is scaled against the same full scale in both chart styles. Charging
// is an additional destination, above the Mac's own system load.
func flowTotal(_ data: Power, _ inputs: [Rail], _ outputs: [Rail]) -> Double {
    func sum(_ rails: [Rail]) -> Double { rails.reduce(0) { $0 + max(0, $1.watts ?? 0) } }
    let load = max(0, data.system ?? 0) + (data.charging ? max(0, data.battery ?? 0) : 0)
    return max(load, sum(inputs), sum(outputs))
}

// The trunk and shoots use the coordinates of the selected 344 × 164 pt
// design. Scale the skeleton, not the thickness, to fit the label columns.
struct BranchTree: Equatable {
    typealias Point = SIMD2<Double>
    struct Limb: Equatable {
        let a, b, c, d: Point
        let start, end, from, to, tint: Double

        func point(_ t: Double) -> Point {
            let u = 1 - t
            let first = a * (u*u*u) + b * (3*t*u*u)
            let last = c * (3*t*t*u) + d * (t*t*t)
            return first + last
        }
    }
    let span, height: Double
    let padding = 7.0
    private(set) var limbs: [Limb] = []
    private(set) var sources: [Double] = []
    var width: Double { span + padding * 2 }

    init(input: [Rail], output: [Rail], total: Double, span: Double, height: Double,
         small: Bool, large: Bool) {
        self.span = span
        self.height = height
        // A dual feed is ordered battery above adapter. Align the labels to
        // the two roots instead of distributing them like the outputs.
        let roots: [Double] = input.count == 2 ? [37,85] : [71]
        sources = roots.map { $0 * height / 101 }
        guard span > 0, height > 0, total > 0, !output.isEmpty else { return }
        let rows = output.indices.filter { (output[$0].watts ?? 0) > 0 }
        guard !rows.isEmpty else { return }
        let scale = min(small ? 0.68 : large ? 1.26 : 1, span / 68, height / 68)
        func share(_ rail: Rail) -> Double { min(1, max(0, rail.watts ?? 0) / total) }
        func y(_ i: Int) -> Double { (Double(rows[i]) + 0.5) * 101 / Double(output.count) }
        func fraction(_ i: Int) -> Double { share(output[rows[i]]) }
        func size(_ f: Double) -> Double { min(3.8, 0.48 + 4.13*f) }
        func tip(_ f: Double) -> Double { 0.42 + 0.79*f }
        func point(_ x: Double, _ y: Double) -> Point {
            Point(padding + (x - 59) * span / 140, y * height / 101)
        }
        @discardableResult
        func branch(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double,
                    _ x2: Double, _ y2: Double, _ x3: Double, _ y3: Double,
                    _ start: Double, _ end: Double, _ from: Double, _ to: Double,
                    _ tint: Double = 1) -> Limb {
            let limb = Limb(a: point(x0,y0), b: point(x1,y1), c: point(x2,y2), d: point(x3,y3),
                            start: start*scale, end: end*scale, from: from, to: to, tint: tint)
            limbs.append(limb)
            return limb
        }
        // The adapter takes the lower, more direct route to the trunk.
        if input.count == 2 {
            let top = share(input[0]), bottom = share(input[1])
            if top > 0 {
                branch(59,37, 77,41, 68,65, 91.5,70,
                       0.66+2.94*top, min(4,0.3+5.29*top), 0,0.235)
            }
            if bottom > 0 {
                branch(59,85, 69,85, 77,74, 87,71,
                       0.66+2.94*bottom, min(4,0.3+5.29*bottom), 0.075,0.235)
            }
        } else {
            branch(59,71, 69,71, 75,74.4, 86,71.5, 3.24,4, 0.055,0.235)
        }
        if rows.count == 1 {
            // Only one measured destination. No decorative offshoots here:
            // an unavailable reading must not look like a second flow.
            let end = y(0)
            branch(86,71.5, 117,63.6, 135,end-6, 165,end-2, 4,2.9, 0.235,0.76)
            branch(165,end-2, 179,end, 190,end-2, 199,end, 2.9,1.7, 0.76,1)
            return
        }

        let upper = (rows.count+1)/2
        let lower = rows.count-upper
        let last = rows.count-1
        let upperPower = (0..<upper).reduce(0.0) { $0 + fraction($1) }
        let lowerPower = (upper..<rows.count).reduce(0.0) { $0 + fraction($1) }
        let topY = y(0), bottomY = y(last)
        let fork = upper == 1 ? 39.0 : min(35, y(upper-1)-7)
        let neck = min(3.85, 1.2 + 3.7*upperPower)
        let shoulder = upper == 3 ? fraction(0) + fraction(1) : fraction(0)
        let top = size(shoulder)
        let bottom = size(lowerPower)
        let elbow = topY+2.2
        let crown = 0.42+2.68*fraction(0)
        branch(86,71.5, 97,68.7, 100,61, 108,55, 4,3.52, 0.235,0.38)
        branch(107,55.75, 117,48, 124,fork+10, 133,fork, neck,top, 0.38,0.563)
        let leading = branch(133,fork, 141,fork-9, 151,elbow+1, 166,elbow, top,crown, 0.563,0.754)
        branch(166,elbow, 175,elbow-0.5, 189,topY-5.5, 199,topY, crown,tip(fraction(0)), 0.754,1)
        branch(108,55, 124,48, 133,67, 152,65, min(3.9,bottom+0.47),bottom, 0.366,0.679)
        let trailing = branch(152,65, 172,63, 181,bottomY+2.7, 199,bottomY,
                              size(fraction(last)),tip(fraction(last)), 0.679,1.075)

        // Plant a twig exactly on its parent, even on tall and narrow plots.
        func shoot(_ parent: Limb, _ t: Double, _ x1: Double, _ y1: Double,
                   _ x2: Double, _ y2: Double, _ x3: Double, _ y3: Double,
                   _ start: Double, _ end: Double, _ to: Double, _ tint: Double = 1) {
            let base = parent.point(t)
            let from = parent.from + (parent.to-parent.from)*t
            limbs.append(Limb(a:base,b:point(x1,y1),c:point(x2,y2),d:point(x3,y3),
                              start:start*scale,end:end*scale,from:from,to:to,tint:tint))
        }
        if upper >= 2 {
            let i = upper-1, end = y(i), r = size(fraction(i))
            let middle = branch(133,fork, 146,fork-12, 164,end-8.5, 181,end-5.5,
                                r+0.32,r, 0.563,0.836)
            branch(181,end-5.5, 188,end-4.3, 191,end+1, 199,end, r,tip(fraction(i)), 0.836,0.94)
            if upper == 3 {
                shoot(leading,0.68, 172,topY+2, 183,y(1)+3, 199,y(1), size(fraction(1)),tip(fraction(1)),0.98)
            } else if !small {
                shoot(middle,0.70, 173,end-7.5, 180,end-12.5, 184,end-14.5, 0.76,0.27,0.832,0.87)
            }
        }
        if lower >= 2 {
            let i = last-1, end = y(i)
            shoot(trailing,0.055, 171,62, 186,end-4, 199,end, size(fraction(i)),tip(fraction(i)),1.012)
            if lower == 3 {
                let end = y(upper)
                branch(129,59, 148,65, 172,end-7, 199,end, size(fraction(upper)),tip(fraction(upper)),0.53,0.966)
            }
        } else if !small {
            shoot(trailing,0.22, 176,70, 181,66, 187,64, 0.89,0.28,0.86,0.89)
        }
        // Fine, leafless shoots stop well before the data column.
        branch(96,66.5, 108,52, 96,46, 107,28, 1.78,0.89, 0.30,0.57,0.94)
        branch(107,28, 112,20, 117,19, 122,12, 0.89,0.35, 0.57,0.70,0.90)
        branch(102,42, 102,34, 98,27, 91,24, 0.73,0.20, 0.458,0.576,0.86)
        branch(131,60.7, 138,67, 139,78, 148,81, 1.04,0.18,0.546,0.73,0.83)
        if !small {
            branch(114,20, 115.5,16, 114,12, 114,10, 0.56,0.15, 0.63,0.69,0.86)
            if topY > 11 {
                shoot(leading,0.58, 160,elbow-1, 160,elbow-6, 163,elbow-9, 0.91,0.28,0.78,0.89)
            }
        }
    }
}
