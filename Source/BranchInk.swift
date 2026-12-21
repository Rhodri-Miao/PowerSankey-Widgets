import SwiftUI

private typealias Point = BranchTree.Point
private extension SIMD2 where Scalar == Double {
    var length: Double { sqrt(dot(self)) }
    func dot(_ other: Self) -> Double { x*other.x + y*other.y }
}
private func clamp(_ x: Double) -> Double { max(0,min(1,x)) }
private func ease(_ x: Double) -> Double { let t=clamp(x); return t*t*(3-2*t) }
private func sq(_ x: Double) -> Double { x*x }

// Each cubic is swept with a smoothly tapering, circular cross section.
// A smooth minimum across different limbs rounds only the inside of a fork.
// This keeps the trunk and its shoots on a single continuous alpha mask.
private struct Sample {
    var distance = 12.0, radius = 0.0, u = 0.0, tint = 0.0
    var normal = Point.zero

    func joined(with b: Sample) -> Sample {
        let alignment = clamp((1-normal.dot(b.normal))*0.5)
        let k = 0.014 + min(3.75,max(0.47,2.15*min(radius,b.radius))) * sqrt(alignment)
        let z = clamp(0.5+0.5*(distance-b.distance)/k)
        if z <= 0 { return self }
        if z >= 1 { return b }
        return Sample(distance:distance+(b.distance-distance)*z-k*z*(1-z),
                      radius:radius+(b.radius-radius)*z, u:u+(b.u-u)*z,
                      tint:tint+(b.tint-tint)*z, normal:normal+(b.normal-normal)*z)
    }

    // A pair of soft reflections at the same positions as the approved still.
    func alpha(gradient: Double, contrast: Bool) -> Double {
        guard distance < 1.84 else { return 0 }
        let amount = ease(0.5-distance/0.48)
        let side = clamp(gradient+0.5)
        let r = max(0.01,radius)
        let edge = exp(-sq((distance+0.39)/0.48))
        let tone = 0.41 + 0.118*(1-side) + 0.132*edge
        let key = (0.78+0.22*ease(u/0.15)) * (1-0.20*ease((u-0.86)/0.15))
        let base = tone*amount*key + 0.036*exp(-sq(distance/1.18))
        let bright = 0.42*amount*exp(-sq((distance+r)/(r*0.8))) + 0.083*exp(-sq(distance/1.28))
        let a = 2*Double.pi*(u-0.134)
        let light = 0.48*exp(22*(cos(a)-1)) + 0.44*exp(124*(cos(a)-1)) + 0.79*exp(66*(cos(a-3.09)-1))
        let alpha = (base + light*bright)*tint
        return clamp(contrast ? max(alpha*1.44, amount*0.76) : alpha)
    }
}

private struct Piece {
    let start, direction: Point
    let lengthSquared, from, step: Double
    let left, right, top, bottom: Int
}

private struct Curve {
    let limb: BranchTree.Limb
    let pieces: [Piece]
    init(_ limb: BranchTree.Limb, scale: Double) {
        self.limb = limb
        let run = (limb.a-limb.b).length + (limb.b-limb.c).length + (limb.c-limb.d).length
        let count = max(12,Int(run*1.2))
        let margin = 2.2 + max(limb.start,limb.end)
        var a = limb.a
        var samples = [Piece]()
        for k in 1...count {
            let b = limb.point(Double(k)/Double(count))
            let v = b-a
            samples.append(Piece(start:a, direction:v, lengthSquared:max(0.000001,v.dot(v)),
                                 from:Double(k-1)/Double(count), step:1/Double(count),
                                 left:Int(floor((min(a.x,b.x)-margin)*scale)),
                                 right:Int(ceil((max(a.x,b.x)+margin)*scale)),
                                 top:Int(floor((min(a.y,b.y)-margin)*scale)),
                                 bottom:Int(ceil((max(a.y,b.y)+margin)*scale))))
            a = b
        }
        pieces = samples
    }
}

extension BranchTree {
    // Only 64 supersampled rows plus the two neighbours used for the normal
    // are kept at once. The widget receives a 2x transparent template image.
    func image(increasedContrast: Bool) -> CGImage? {
        guard !limbs.isEmpty, width > 0, height > 0, width <= 1024, height <= 1024 else { return nil }
        let w = Int(ceil(width*2)), h = Int(ceil(height*2))
        let res = 4.0, stride = w*2, rows = 64
        let curves = limbs.map { Curve($0,scale:res) }
        var bytes = [UInt8](repeating:0,count:w*h*4)
        var field = [Sample](repeating:Sample(),count:stride*(rows+2))
        var scratch = [Sample](repeating:Sample(),count:field.count)
        var touched = [Int]()
        for first in Swift.stride(from:0,to:h*2,by:rows) {
            let last = min(h*2,first+rows)
            let origin = first-1
            if first > 0 {
                field.withUnsafeMutableBufferPointer { $0.update(repeating:Sample()) }
            }
            for curve in curves {
                let limb = curve.limb
                for part in curve.pieces {
                    let left=max(0,part.left), right=min(stride-1,part.right)
                    let top=max(origin,part.top), bottom=min(last,part.bottom)
                    guard left<=right, top<=bottom else { continue }
                    for j in top...bottom {
                        let y = (Double(j)+0.5)/res
                        let row = (j-origin)*stride
                        for i in left...right {
                            let index = row+i
                            let p = Point((Double(i)+0.5)/res,y)-part.start
                            let fraction = clamp(p.dot(part.direction)/part.lengthSquared)
                            let t = part.from+fraction*part.step
                            let r = limb.start+(limb.end-limb.start)*(0.8*t+0.2*ease(t))
                            let v = p-fraction*part.direction
                            let len = v.length
                            let d = len-r
                            if d>2.12 || d>=scratch[index].distance { continue }
                            if scratch[index].distance>11 { touched.append(index) }
                            scratch[index] = Sample(distance:d,radius:r,u:limb.from+(limb.to-limb.from)*t,
                                                    tint:limb.tint,normal:v/max(0.001,len))
                        }
                    }
                }
                for index in touched {
                    field[index] = field[index].joined(with:scratch[index])
                    scratch[index] = Sample()
                }
                touched.removeAll(keepingCapacity:true)
            }
            for j in (first/2)..<(last/2) {
                for i in 0..<w {
                    let index = (2*j-origin)*stride + i*2
                    var opacity = 0.0
                    for offset in 0..<4 {
                        let n = index+(offset/2)*stride+(offset%2)
                        if field[n].distance >= 1.84 {continue}
                        let gradient = (field[n+stride].distance-field[n-stride].distance)*res*0.25
                        opacity += field[n].alpha(gradient:gradient,contrast:increasedContrast)
                    }
                    let l = UInt8((255*opacity/4).rounded())
                    let k = (j*w+i)*4
                    bytes[k]=l; bytes[k+1]=l; bytes[k+2]=l; bytes[k+3]=l
                }
            }
        }
        guard let provider = CGDataProvider(data:Data(bytes) as CFData) else { return nil }
        return CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:4*w,
                       space:CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
    }
}

struct BranchInk: View {
    let tree: BranchTree
    @Environment(\.colorSchemeContrast) private var contrast
    // Reuse the latest mask when SwiftUI re-evaluates an unchanged reading.
    // Never retain the field buffers or cache a sequence of sensor readings.
    @MainActor private static var previous: (BranchTree,Bool,CGImage)?
    private var mask: CGImage? {
        let high = contrast == .increased
        if let (shape,c,image) = Self.previous, shape == tree, c == high { return image }
        guard let image = tree.image(increasedContrast:high) else { return nil }
        Self.previous = (tree,high,image)
        return image
    }
    var body: some View {
        if let image = mask {
            Image(decorative:image,scale:2,orientation:.up)
                .renderingMode(.template)
                .resizable().interpolation(.high)
                .frame(width:tree.width,height:tree.height)
                .accessibilityHidden(true)
        }
    }
}
