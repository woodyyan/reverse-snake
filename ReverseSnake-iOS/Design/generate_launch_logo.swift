// Snake Feast launch-screen mark generator (macOS, no dependencies).
//
// Same "S-Evolve" geometry as Design/generate_icon.swift, but transparent
// (no backdrop) and colour-matched to each in-game palette:
//   light -> Daylight palette (ink-green snake, coral player)
//   dark  -> Nocturne palette (cool-blue snake, orange player)
//
// Build & run (from ReverseSnake-iOS/):
//   swiftc -O Design/generate_launch_logo.swift -o /tmp/sf-launch-gen
//   /tmp/sf-launch-gen /tmp/LaunchLogo-Light.png light
//   /tmp/sf-launch-gen /tmp/LaunchLogo-Dark.png  dark
//   for f in Light Dark; do
//     sips -c 760 760 /tmp/LaunchLogo-$f.png --out /tmp/LaunchLogo-$f-crop.png
//     for s in 1 2 3; do
//       px=$((96*s))
//       sips -z $px $px /tmp/LaunchLogo-$f-crop.png --out \
//         Design/launch-screen/assets/LaunchLogo-$f@${s}x.png
//     done
//   done
//
// 96pt intrinsic size -> 1x 96px / 2x 192px / 3x 288px.

import AppKit
import CoreGraphics
import Foundation

let S: CGFloat = 1024
let cs = CGColorSpaceCreateDeviceRGB()
let args = CommandLine.arguments
let out = args.count > 1 ? args[1] : "LaunchLogo.png"
let mode = args.count > 2 ? args[2] : "light"   // "light" | "dark"

guard let ctx = CGContext(data: nil, width: Int(S), height: Int(S),
                          bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
    fatalError("Unable to create bitmap context")
}
ctx.translateBy(x: 0, y: S)
ctx.scaleBy(x: 1, y: -1)

// MARK: - Helpers

func rgba(_ h: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: cs, components: [CGFloat((h >> 16) & 255) / 255,
                                         CGFloat((h >> 8) & 255) / 255,
                                         CGFloat(h & 255) / 255, a])!
}

func mix(_ x: CGColor, _ y: CGColor, _ t: CGFloat) -> CGColor {
    let p = x.components!, q = y.components!
    return CGColor(colorSpace: cs, components: (0..<4).map { p[$0] + (q[$0] - p[$0]) * t })!
}

func gradient(_ stops: [(CGFloat, CGColor)]) -> CGGradient {
    CGGradient(colorsSpace: cs, colors: stops.map { $0.1 } as CFArray, locations: stops.map { $0.0 })!
}

func glow(_ c: CGPoint, _ r: CGFloat, _ color: CGColor, _ a: CGFloat) {
    ctx.drawRadialGradient(gradient([(0, color.copy(alpha: a)!), (1, color.copy(alpha: 0)!)]),
                           startCenter: c, startRadius: 0, endCenter: c, endRadius: r, options: [])
}

/// Dense polyline through axis-aligned way-points with rounded (quadratic)
/// corners, so the snake can be shaded and tapered along its length.
func roundedPolyline(_ p: [CGPoint], radius r: CGFloat) -> [CGPoint] {
    func unit(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
        let l = hypot(b.x - a.x, b.y - a.y)
        return CGPoint(x: (b.x - a.x) / l, y: (b.y - a.y) / l)
    }
    func line(_ a: CGPoint, _ b: CGPoint) -> [CGPoint] {
        let n = max(2, Int(hypot(b.x - a.x, b.y - a.y) / 2))
        return (0...n).map {
            let t = CGFloat($0) / CGFloat(n)
            return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }
    }
    func quad(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint) -> [CGPoint] {
        (0...90).map { i in
            let t = CGFloat(i) / 90, u = 1 - t
            return CGPoint(x: u * u * a.x + 2 * u * t * c.x + t * t * b.x,
                           y: u * u * a.y + 2 * u * t * c.y + t * t * b.y)
        }
    }
    var pts: [CGPoint] = [], cur = p[0]
    for i in 1..<(p.count - 1) {
        let d1 = unit(p[i - 1], p[i]), d2 = unit(p[i], p[i + 1])
        let s = CGPoint(x: p[i].x - d1.x * r, y: p[i].y - d1.y * r)
        let e = CGPoint(x: p[i].x + d2.x * r, y: p[i].y + d2.y * r)
        pts += line(cur, s); pts += quad(s, p[i], e); cur = e
    }
    return pts + line(cur, p[p.count - 1])
}

// MARK: - Palette per appearance (mirrors Theme.swift)

struct Look {
    let tail: CGColor, head: CGColor
    let orb: CGColor, orbHi: CGColor
    let halo: CGFloat
}

let look: Look
switch mode {
case "dark":
    look = Look(tail: rgba(0x0F2C45), head: rgba(0x5CC8FF),
                orb: rgba(0xFF7A2F), orbHi: rgba(0xFFC08F), halo: 0.42)
default:
    look = Look(tail: rgba(0x7FB79B), head: rgba(0x1F6B52),
                orb: rgba(0xFF5A47), orbHi: rgba(0xFFB2A8), halo: 0.16)
}

// MARK: - Snake: flat S, tail (bottom-left) -> head (top-right)

let spine = roundedPolyline([
    CGPoint(x: 300, y: 742), CGPoint(x: 660, y: 742),
    CGPoint(x: 660, y: 516), CGPoint(x: 350, y: 516),
    CGPoint(x: 350, y: 290), CGPoint(x: 566, y: 290)
], radius: 104)

let tailW: CGFloat = 62, headW: CGFloat = 124
ctx.setLineCap(.round)
let n = spine.count
for i in 0..<(n - 1) {
    let t = CGFloat(i) / CGFloat(n - 1)
    ctx.setStrokeColor(mix(look.tail, look.head, pow(t, 0.9)))
    ctx.setLineWidth(tailW + (headW - tailW) * t)
    ctx.beginPath()
    ctx.move(to: spine[i])
    ctx.addLine(to: spine[i + 1])
    ctx.strokePath()
}

// MARK: - Player orb: halo + radial core with highlight

let prey = CGPoint(x: 742, y: 290)
let orbR: CGFloat = 78
glow(prey, orbR * 2.4, look.orb, look.halo)
ctx.saveGState()
ctx.addEllipse(in: CGRect(x: prey.x - orbR, y: prey.y - orbR, width: orbR * 2, height: orbR * 2))
ctx.clip()
let hi = CGPoint(x: prey.x - orbR * 0.24, y: prey.y - orbR * 0.30)
ctx.drawRadialGradient(gradient([(0, look.orbHi), (0.45, look.orb), (1, look.orb)]),
                       startCenter: hi, startRadius: 0, endCenter: hi, endRadius: orbR * 1.4,
                       options: [.drawsAfterEndLocation])
ctx.restoreGState()

// MARK: - Export

guard let image = ctx.makeImage(),
      let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
    fatalError("Unable to encode PNG")
}
try data.write(to: URL(fileURLWithPath: out))
print("wrote \(out) (\(mode))")
