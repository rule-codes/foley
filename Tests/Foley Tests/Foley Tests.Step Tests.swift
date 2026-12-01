import Foundation
import Testing

@testable import Foley

extension `Foley Tests` {
    static let rate = 48_000.0
    static let interval = Time.Duration.seconds(1 / 48_000.0)

    static func rms(_ values: some Swift.Collection<Double>) -> Double {
        (values.reduce(0) { $0 + $1 * $1 } / Double(Swift.max(values.count, 1))).squareRoot()
    }
}

extension `Foley Tests` {
    @Test func `A step is silent until the foot touches and has died away by its end`() {
        for weight in [0.0, 0.5, 1.0] {
            let heard = Foley.Step(weight: weight).pressures(interval: Self.interval).map(\.underlying)
            #expect(heard.count == 12_000)
            #expect(heard.prefix(Int(0.005 * Self.rate) - 1).allSatisfy { $0 == 0 })
            #expect(Self.rms(heard) > 0)
            #expect(Self.rms(heard.suffix(Int(0.1 * Self.rate))) < 1e-6)
        }
    }

    @Test func `A heavier foot lands louder on the road`() {
        let light = Self.rms(Foley.Step(weight: 0).pressures(interval: Self.interval).map(\.underlying))
        let heavy = Self.rms(Foley.Step(weight: 1).pressures(interval: Self.interval).map(\.underlying))
        #expect(20 * log10(heavy / light) > 6, "\(20 * log10(heavy / light)) dB")
    }

    /// Lysmer's footing gives as a spring in series with the pad, so the landing lasts longer than the pad's Hertz
    /// time on a rigid floor, 2.94 δ*/v, and the soil under it gives no more than the pad does.
    @Test func `The soil gives under the pad, and the landing outlasts Hertz's time on a rigid floor`() {
        let step = Foley.Step(weight: 0.5)
        let dt = 1 / Self.rate
        let landing = step.landing(count: 12_000, interval: dt, distance: 1)
        let touching = landing.depths.filter { $0 > 0 }.count
        let modulus = step.foot.elastic.contact(with: step.ground.soil).underlying
        let m = step.foot.mass.underlying
        let deepest = pow(15 * m * 0.25 / (16 * modulus * step.foot.radius.underlying.squareRoot()), 0.4)
        let hertz = 2.94 * deepest / 0.5
        #expect(Double(touching) * dt > hertz)
        #expect(Double(touching) * dt < 2 * hertz, "\(Double(touching) * dt) s against \(hertz) s")
    }

    /// Each knocked grain is a sphere whose speed falls from u to rest: its near-field term integrates to
    /// ρ₀ b³ cos θ (−u) / (2 r²) and its far-field term to nothing, so the whole knock integrates to no more than
    /// ρ₀ b³ u / (2 r²).
    @Test func `A knocked grain's sound integrates to its change of speed`() {
        var ground = Foley.Ground.road
        ground.smallest = Space.Physical.metres(0.002)
        ground.largest = Space.Physical.metres(0.002)
        ground.fewest = 1
        ground.most = 1
        let step = Foley.Step(weight: 0.5, ground: ground, seed: 7)
        let depths = (0..<4_800).map { Double($0) * 1e-6 }
        let speeds = [Double](repeating: 0.4, count: 4_800)
        var out = [Double](repeating: 0, count: 4_800)
        step.knock(into: &out, depths: depths, speeds: speeds, interval: 1 / Self.rate, distance: 1)
        let integral = out.reduce(0, +) / Self.rate
        let bound = 1.204 * 0.008 * 1e-6 * 0.4 / 2
        #expect(abs(integral) <= bound * (1 + 1e-9))
        #expect(Self.rms(out) > 0)
    }

    @Test func `The same seed treads the same grit, another seed other grit`() {
        let first = Foley.Step(weight: 0.5, seed: 1).pressures(interval: Self.interval)
        let again = Foley.Step(weight: 0.5, seed: 1).pressures(interval: Self.interval)
        let other = Foley.Step(weight: 0.5, seed: 2).pressures(interval: Self.interval)
        #expect(first == again)
        #expect(first != other)
    }
}
