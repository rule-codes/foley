import Foundation
import Testing

@testable import Foley

extension `Foley Tests` {
    @Test func `A puff rises to its peak speed and dies away`() {
        let puff = Foley.Puff()
        #expect(puff.speed(at: Time.Duration.seconds(0)).underlying == 0)
        #expect(abs(puff.speed(at: Time.Duration.seconds(0.03)).underlying - 15) < 1e-9)
        #expect(abs(puff.speed(at: Time.Duration.seconds(0.13)).underlying - 15 * exp(-1)) < 1e-9)
        #expect(puff.speed(at: Time.Duration.seconds(0.4)).underlying == 0)
    }

    /// Around its peak the breath is as loud as Lighthill's law gives for a steady jet at that speed.
    @Test func `At its peak a puff is as loud as Lighthill's jet`() {
        let puff = Foley.Puff()
        let heard = puff.pressures(interval: Self.interval).map(\.underlying)
        #expect(heard.count == 19_200)
        let window = heard[Int(0.02 * Self.rate)..<Int(0.05 * Self.rate)]
        let speeds = stride(from: 0.02, to: 0.05, by: 1 / Self.rate).map { puff.speed(at: Time.Duration.seconds($0)) }
        let law = Self.rms(
            speeds.map { puff.jet.pressure(speed: $0, air: .room, distance: Space.Physical.metres(1)).underlying }
        )
        #expect(abs(20 * log10(Self.rms(window) / law)) < 1.5, "\(Self.rms(window)) against \(law)")
    }

    /// The noise's mean frequency, read as the root-mean-square of its slope over its own, sinks as the breath
    /// slows, as its peak St U / D does.
    @Test func `A puff falls in pitch as it dies`() {
        let heard = Foley.Puff().pressures(interval: Self.interval).map(\.underlying)
        func pitch(_ from: Double, _ to: Double) -> Double {
            let part = Array(heard[Int(from * Self.rate)..<Int(to * Self.rate)])
            let slope = zip(part.dropFirst(), part).map { $0 - $1 }
            return Self.rms(slope) / Self.rms(part)
        }
        #expect(pitch(0.2, 0.3) < pitch(0.02, 0.06))
    }
}
