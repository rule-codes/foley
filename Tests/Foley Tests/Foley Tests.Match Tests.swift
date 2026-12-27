import Foundation
import Testing

@testable import Foley

extension `Foley Tests` {
    static let match: Foley.Match = {
        do throws(Acoustics.Plate.Error) {
            return try Foley.Match()
        } catch {
            fatalError("the match: \(error)")
        }
    }()

    @Test func `The box's side rings first where a simply supported plate does`() {
        let d = 4e9 * pow(0.000_6, 3) / (12 * (1 - 0.09))
        let expected = Double.pi / 2 * (d / (700 * 0.000_6)).squareRoot() * (1 / (0.053 * 0.053) + 1 / (0.016 * 0.016))
        let lowest = Self.match.box.modes[0].frequency.underlying
        #expect(abs(lowest / expected - 1) < 0.03, "\(lowest) Hz against \(expected) Hz")
    }

    @Test func `The scrape sounds while the head is on the strip, the flare once it catches`() throws {
        let match = Self.match
        let count = Int(Foley.Match.length.underlying * Self.rate)
        let scrape = try match.scrape(count: count, interval: 1 / Self.rate, distance: Space.Physical.metres(1), seed: 0)
        let flare = match.flare(count: count, interval: Self.interval, distance: Space.Physical.metres(1), seed: 0)
        let touch = Int(0.005 * Self.rate)
        let caught = Int(0.065 * Self.rate)
        #expect(scrape.prefix(touch).allSatisfy { $0 == 0 })
        #expect(Self.rms(scrape[touch..<caught]) > 0)
        #expect(Self.rms(scrape.suffix(Int(0.5 * Self.rate))) < 1e-6)
        #expect(flare.prefix(caught).allSatisfy { $0 == 0 })
        #expect(Self.rms(flare[caught...]) > 0)
        let whole = try match.pressures(interval: Self.interval).map(\.underlying)
        #expect(whole.count == count)
        #expect(zip(whole, zip(scrape, flare)).allSatisfy { abs($0 - ($1.0 + $1.1)) < 1e-12 })
    }

    @Test func `Twice the grains' slope scrapes 6 dB louder`() throws {
        var steep = Self.match
        steep.slope = 2 * Self.match.slope
        let count = 4_800
        let soft = try Self.match.scrape(count: count, interval: 1 / Self.rate, distance: Space.Physical.metres(1), seed: 3)
        let loud = try steep.scrape(count: count, interval: 1 / Self.rate, distance: Space.Physical.metres(1), seed: 3)
        #expect(abs(20 * log10(Self.rms(loud) / Self.rms(soft)) - 20 * log10(2.0)) < 1e-9)
    }

    @Test func `The flame's heat release flares and settles to the steady flame`() {
        let match = Self.match
        #expect(match.release(at: Time.Duration.seconds(0.06)).underlying == 0)
        let flared = (0..<100).map { match.release(at: Time.Duration.seconds(0.065 + Double($0) * 0.001)).underlying }
        #expect(flared.max()! > 40)
        #expect(flared.max()! < 60)
        #expect(abs(match.release(at: Time.Duration.seconds(5)).underlying - 20) < 1e-6)
    }

    @Test func `The same seed strikes the same match, another seed another`() throws {
        let first = try Self.match.pressures(interval: Self.interval, seed: 1)
        let again = try Self.match.pressures(interval: Self.interval, seed: 1)
        let other = try Self.match.pressures(interval: Self.interval, seed: 2)
        #expect(first == again)
        #expect(first != other)
    }
}
