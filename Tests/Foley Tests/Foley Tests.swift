import Foundation
import Testing

@testable import Foley

@Suite struct `Foley Tests` {}

extension `Foley Tests` {
    static let door: Foley.Body = {
        do throws(Acoustics.Plate.Error) {
            return try Foley.Body.door()
        } catch {
            fatalError("the door: \(error)")
        }
    }()

    static let floorboard: Foley.Body = {
        do throws(Acoustics.Plate.Error) {
            return try Foley.Body.floorboard()
        } catch {
            fatalError("the floorboard: \(error)")
        }
    }()

    /// The kinetic energy the modes are left with, Σ ½ M |U|².
    static func energy(_ strike: Foley.Strike, on body: Foley.Body) -> Double {
        zip(body.modes, strike.rings).reduce(0) { sum, pair in
            sum + 0.5 * pair.0.mass.underlying * (pair.1.real.value * pair.1.real.value + pair.1.imaginary.value * pair.1.imaginary.value)
        }
    }
}

extension `Foley Tests` {
    /// A 10 g steel ball on a 40 mm door presses as Hertz's sphere on a half-space: the door is far heavier and its
    /// bending gives little beside the contact, so the contact lasts 2.94 δ*/v within 10%.
    @Test func `A small hard ball on a thick door is in contact for Hertz's time`() {
        let ball = Foley.Striker.part(of: .steel, mass: Mass.kilograms(0.01), radius: Space.Physical.metres(0.007))
        let body = Self.door
        let strike = body.struck(at: body.vertex(along: 0.5, across: 0.5), by: ball, speed: Velocity.amount(1))
        let modulus = ball.elastic.contact(with: body.material.elastic).underlying
        let deepest = pow(15 * 0.01 * 1 / (16 * modulus * 0.007.squareRoot()), 0.4)
        let hertz = 2.94 * deepest / 1
        #expect(abs(strike.duration.underlying / hertz - 1) < 0.1, "\(strike.duration.underlying) against \(hertz)")
    }

    /// The modes never take more than the striker brought, and a strike leaves them ringing.
    @Test func `A strike leaves the modes no more energy than the striker brought`() {
        for weight in [0.0, 0.5, 1.0] {
            let foot = Foley.Striker.foot(weight: weight)
            let body = Self.floorboard
            let strike = body.struck(at: body.vertex(along: 0.4, across: 0.5), by: foot, speed: Velocity.amount(0.5))
            let brought = 0.5 * foot.mass.underlying * 0.25
            let left = Self.energy(strike, on: body)
            #expect(left > 0)
            #expect(left <= brought * (1 + 1e-6))
        }
    }

    /// A bar solved at one thickness and scaled rings at the frequency asked of it.
    @Test func `A tuned bar rings at its frequency`() throws {
        for (material, frequency) in [(Foley.Material.brass, 2_400.0), (.steel, 3_200), (.bronze, 1_320)] {
            let bar = try Foley.Body.bar(of: material, length: Space.Physical.metres(0.05), ringing: Frequency.hertz(frequency))
            let first = try #require(bar.bending.first).frequency.underlying
            #expect(abs(first / frequency - 1) < 0.01, "\(first) for \(frequency)")
        }
    }

    /// A struck mode rings as Re(U e^(iωt)) e^(−σt).
    @Test func `A mode rings at its frequency and falls at its decay`() {
        var out = [Double](repeating: 0, count: 480)
        Foley.Body.ring(into: &out, from: 0, amplitude: Complex.Number(2, 0), omega: 2 * .pi * 1_000, sigma: 50, step: 1 / 48_000.0)
        for j in [0, 7, 100, 333] {
            let t = Double(j) / 48_000
            #expect(abs(out[j] - 2 * cos(2 * .pi * 1_000 * t) * exp(-50 * t)) < 1e-9)
        }
    }

    /// Nothing is heard before the step, and a donkey's hoof on the boards is louder than a cat's paw. At the same
    /// landing speed fifty times the mass is only about 6 dB louder (0.0076 against 0.015 Pa r.m.s. at 1 m): the
    /// heavier, softer contact lasts longer and reaches only the board's lowest modes.
    @Test func `A heavier footfall on the boards is louder, and silent before it lands`() {
        let body = Self.floorboard
        let interval = Time.Duration.seconds(1 / 48_000.0)
        func heard(_ weight: Double) -> [Double] {
            let strike = body.struck(at: body.vertex(along: 0.4, across: 0.5), by: .foot(weight: weight), speed: Velocity.amount(0.5))
            return body.pressures([(Time.Duration.seconds(0.01), strike)], count: 9_600, interval: interval).map(\.underlying)
        }
        let cat = heard(0)
        let donkey = heard(1)
        #expect(cat.prefix(480).allSatisfy { $0 == 0 })
        #expect(cat.allSatisfy { $0.isFinite } && donkey.allSatisfy { $0.isFinite })
        func rms(_ x: [Double]) -> Double { (x.reduce(0) { $0 + $1 * $1 } / Double(x.count)).squareRoot() }
        #expect(rms(cat) > 0)
        #expect(rms(donkey) > 1.5 * rms(cat), "cat \(rms(cat)) Pa, donkey \(rms(donkey)) Pa")
    }

    /// A chosen loss changes the loss alone.
    @Test func `A material at a chosen loss keeps how it bends and gives`() {
        let held = Foley.Material.brass.losing(Loss.amount(0.02))
        #expect(held.loss == Loss.amount(0.02))
        #expect(held.plate == Foley.Material.brass.plate)
        #expect(held.elastic == Foley.Material.brass.elastic)
    }

    /// A mode at f under the loss worked out from a ring time τ falls to 1/e at τ: e^(−π f η τ) = e^(−1).
    @Test func `A material ringing for a time lets a mode at its frequency fall to 1 over e then`() {
        let (frequency, time) = (2_400.0, 0.8)
        let material = Foley.Material.bronze.ringing(for: Time.Duration.seconds(time), at: Frequency.hertz(frequency))
        let sigma = Double.pi * frequency * material.loss.underlying
        #expect(abs(exp(-sigma * time) - exp(-1)) < 1e-12)
        #expect(material.plate == Foley.Material.bronze.plate)
    }
}
