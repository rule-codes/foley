import Foundation
import Testing

@testable import Foley

extension `Foley Tests` {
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

    @Test func `A swung stick whistles at its shedding frequency at the top of the swing`() throws {
        let swing = Self.swing(peak: 20)
        let rate = 48_000.0
        let heard = try swing.pressures(interval: Time.Duration.seconds(1 / rate)).map(\.underlying)
        #expect(heard.count == 24_000)
        #expect(heard.prefix(32).allSatisfy { abs($0) < 1e-12 })
        let middle = Array(heard[11_520..<12_480])
        let crossings = zip(middle, middle.dropFirst()).filter { $0 < 0 && $1 >= 0 }.count
        let expected = swing.bodies[0].cylinder.shedding(speed: Velocity.amount(20), air: .room)!.underlying * 0.02
        #expect(abs(Double(crossings) - expected) <= 2, "\(crossings) cycles in 20 ms against \(expected)")
    }

    @Test func `A swing twice as fast is eighteen decibels louder`() throws {
        func top(_ peak: Double) throws -> Double {
            let heard = try Self.swing(peak: peak).pressures(interval: Time.Duration.seconds(1 / 48_000.0)).map(\.underlying)
            return heard[11_000..<13_000].map(abs).max() ?? 0
        }
        let gain = try 20 * log10(top(20) / top(10))
        #expect(abs(gain - 18.06) < 0.5, "\(gain) dB")
    }
}
