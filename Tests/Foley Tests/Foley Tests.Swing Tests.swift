import Foundation
import Testing

@testable import Foley

extension `Foley Tests` {
    /// A 6 mm stick swung to 20 m/s, a metre away, its lift toward the listener.
    static func swing(peak: Double) -> Foley.Swing {
        let stick = Acoustics.Turbulence.Cylinder(
            diameter: Space.Physical.metres(0.006),
            span: Space.Physical.metres(0.5),
            lift: 0.5,
            correlation: Space.Physical.metres(0.03)
        )
        return Foley.Swing(
            bodies: [Acoustics.Turbulence.Body(cylinder: stick, distance: Space.Physical.metres(1), alignment: 1)],
            peak: Velocity.amount(peak),
            duration: Time.Duration.seconds(0.5)
        )
    }

    /// At the top of the swing the stick whistles at its shedding frequency St U / d, and it is silent at rest.
    @Test func `A swung stick whistles at its shedding frequency at the top of the swing`() {
        let swing = Self.swing(peak: 20)
        let rate = 48_000.0
        let heard = swing.pressures(interval: Time.Duration.seconds(1 / rate)).map(\.underlying)
        #expect(heard.count == 24_000)
        #expect(heard.prefix(32).allSatisfy { abs($0) < 1e-12 })
        let middle = Array(heard[11_520..<12_480])
        let crossings = zip(middle, middle.dropFirst()).filter { $0 < 0 && $1 >= 0 }.count
        let expected = swing.bodies[0].cylinder.shedding(speed: Velocity.amount(20), air: .room)!.underlying * 0.02
        #expect(abs(Double(crossings) - expected) <= 2, "\(crossings) cycles in 20 ms against \(expected)")
    }

    /// Twice as fast is 18 dB louder at the top: the U⁶ law of the aeolian tone's intensity.
    @Test func `A swing twice as fast is eighteen decibels louder`() {
        func top(_ peak: Double) -> Double {
            let heard = Self.swing(peak: peak).pressures(interval: Time.Duration.seconds(1 / 48_000.0)).map(\.underlying)
            return heard[11_000..<13_000].map(abs).max() ?? 0
        }
        let gain = 20 * log10(top(20) / top(10))
        #expect(abs(gain - 18.06) < 0.5, "\(gain) dB")
    }
}
