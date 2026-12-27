import Testing

@testable import Foley

extension `Foley Tests` {
    static func rms(_ strike: Foley.Strike) -> Double {
        strike.rings.reduce(0) { $0 + $1.real.value * $1.real.value + $1.imaginary.value * $1.imaginary.value }.squareRoot()
    }

    @Test func `A slam drives a door harder than a footfall of no weight`() {
        let body = Self.door
        let slam = body.slammed()
        let tread = body.trodden(weight: 0)

        #expect(Self.energy(slam, on: body) > Self.energy(tread, on: body))
        #expect(Self.rms(slam) > 0)
    }

    @Test func `The door frame is the heaviest striker`() {
        #expect(Foley.Striker.frame.mass.underlying > Foley.Striker.foot(weight: 1).mass.underlying)
    }

    @Test func `A strike is silent until its delay, then sounds`() throws {
        let body = Self.floorboard
        let heard = try body.pressures(
            body.trodden(weight: 0.5),
            after: Time.Duration.seconds(0.01),
            lasting: Time.Duration.seconds(0.05),
            interval: Self.interval
        ).map(\.underlying)

        #expect(heard.count == 2_400)
        #expect(heard.prefix(479).allSatisfy { $0 == 0 })
        #expect(Self.rms(heard) > 0)
    }

    @Test func `A body with no modes is struck without ringing`() throws {
        let body = try Foley.Body(
            length: Space.Physical.metres(0.1),
            width: Space.Physical.metres(0.1),
            thickness: Space.Physical.metres(0.001),
            material: .steel,
            edge: .free,
            cells: (columns: 2, rows: 2),
            count: 0
        )

        try #expect(body.struck(at: body.vertex(along: 0, across: 0), by: .frame, speed: Velocity.amount(1)).rings.isEmpty)
    }

    @Test func `A stronger breeze is louder, and fades in and out`() throws {
        let calm = try Foley.Breeze(strength: 0).pressures(lasting: Time.Duration.seconds(0.5), interval: Self.interval).map(\.underlying)
        let gale = try Foley.Breeze(strength: 1).pressures(lasting: Time.Duration.seconds(0.5), interval: Self.interval).map(\.underlying)

        #expect(gale.count == 24_000)
        #expect(Self.rms(gale) > Self.rms(calm))
        #expect(gale.first == 0)
    }
}
