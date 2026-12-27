import Testing

@testable import Foley

extension `Foley Tests` {
    static let nowhere = [0, -1, .nan].map { Time.Duration.seconds($0) }

    @Test(arguments: nowhere)
    func `No sound has samples at an interval that is not above zero`(interval: Time.Duration.Value<Double>) {
        let body = Self.floorboard
        let strike = body.slammed()
        #expect(throws: Foley.Error.interval) { try body.pressures([(Time.Duration.seconds(0), strike)], count: 8, interval: interval) }
        #expect(throws: Foley.Error.interval) { try body.pressures(strike, lasting: Time.Duration.seconds(1), interval: interval) }
        #expect(throws: Foley.Error.interval) {
            try Foley.Breeze(strength: 1).pressures(lasting: Time.Duration.seconds(1), interval: interval)
        }
        #expect(throws: Foley.Error.interval) { try Self.match.pressures(interval: interval) }
        #expect(throws: Foley.Error.interval) { try Foley.Puff().pressures(interval: interval) }
        #expect(throws: Foley.Error.interval) { try Foley.Step(weight: 1).pressures(interval: interval) }
        #expect(throws: Foley.Error.interval) { try Self.swing(peak: 20).pressures(interval: interval) }
    }

    @Test(arguments: [Double.nan, .infinity, 1e300])
    func `A sound of more samples than can be counted is refused`(seconds: Double) {
        let lasting = Time.Duration.seconds(seconds)
        #expect(throws: Foley.Error.interval) { try Foley.Puff(duration: lasting).pressures(interval: Self.interval) }
        #expect(throws: Foley.Error.interval) { try Foley.Breeze(strength: 1).pressures(lasting: lasting, interval: Self.interval) }
    }

    @Test func `A sound that lasts less than no time has no samples`() throws {
        let lasting = Time.Duration.seconds(-1.0)
        let body = Self.floorboard
        #expect(try body.pressures(body.slammed(), lasting: lasting, interval: Self.interval).isEmpty)
        #expect(try Foley.Breeze(strength: 1).pressures(lasting: lasting, interval: Self.interval).isEmpty)
        #expect(try Foley.Puff(duration: lasting).pressures(interval: Self.interval).isEmpty)
    }

    @Test func `More samples than an array can hold are refused`() {
        #expect(throws: Foley.Error.count) { try Self.floorboard.pressures([], count: .max, interval: Self.interval) }
    }

    @Test func `A place that is no number is on no body, and one past an edge is on that edge`() throws {
        let body = Self.door
        #expect(throws: Foley.Error.place) { try body.vertex(along: .nan, across: 0) }
        #expect(throws: Foley.Error.place) { try body.vertex(along: 0, across: .nan) }
        #expect(try body.vertex(along: -.infinity, across: -1) == Ordinal(0 as UInt))
        #expect(try body.vertex(along: 2, across: .infinity) == Ordinal(UInt(21 * 9 - 1)))
        #expect(try body.vertex(along: 0.5, across: 0.25) == Ordinal(UInt(2 * 21 + 10)))
    }

    @Test func `A slam lands on the far edge's middle and a footfall two fifths along`() throws {
        for body in [Self.door, Self.floorboard] {
            let frame = try body.struck(at: body.vertex(along: 0.5, across: 1), by: .frame, speed: Velocity.amount(1.5))
            let foot = try body.struck(at: body.vertex(along: 0.4, across: 0.5), by: .foot(weight: 0.5), speed: Velocity.amount(0.5))
            #expect(body.slammed() == frame)
            #expect(body.trodden(weight: 0.5) == foot)
        }
    }

    @Test func `Two fifths of any number of cells is the nearest whole cell`() {
        #expect((0...UInt16.max).allSatisfy { Foley.Body.tread($0) == UInt16((0.4 * Double($0)).rounded()) })
    }

    @Test(arguments: [Ordinal(UInt.max), Ordinal(UInt(Int.max)), Ordinal(UInt(41 * 5))])
    func `A strike beside the body leaves it still`(vertex: Ordinal) {
        let strike = Self.floorboard.struck(at: vertex, by: .foot(weight: 0), speed: Velocity.amount(0.5))
        #expect(strike.rings.count == 48)
        #expect(strike.rings.allSatisfy { $0.real.value == 0 && $0.imaginary.value == 0 })
    }

    @Test func `A strike with fewer rings than the body has modes is refused`() {
        let strike = Foley.Strike(duration: Time.Duration.seconds(0.001), rings: [])
        #expect(throws: Foley.Error.rings) {
            try Self.floorboard.pressures(strike, lasting: Time.Duration.seconds(0.01), interval: Self.interval)
        }
    }

    @Test(arguments: [Double.nan, .infinity, -.infinity])
    func `A strike at no moment is refused`(seconds: Double) {
        let body = Self.floorboard
        let strikes = [(time: Time.Duration.seconds(seconds), strike: body.slammed())]
        #expect(throws: Foley.Error.time) { try body.pressures(strikes, count: 8, interval: Self.interval) }
    }

    @Test(arguments: [1e300, -1e300])
    func `A strike long after or long before the sound is not heard`(seconds: Double) throws {
        let body = Self.floorboard
        let heard = try body.pressures([(Time.Duration.seconds(seconds), body.slammed())], count: 64, interval: Self.interval)
        #expect(heard.count == 64)
        #expect(heard.allSatisfy { $0.underlying == 0 })
    }

    @Test func `A bar of no shape is refused, and one of too many modes is the plate's error`() {
        func bar(aspect: Double, count: Cardinal) throws(Foley.Error) -> Foley.Body {
            try Foley.Body.bar(
                of: .steel,
                length: Space.Physical.metres(0.05),
                aspect: aspect,
                ringing: Frequency.hertz(2_400),
                count: count
            )
        }
        for aspect in [Double.nan, .infinity, 1e300] {
            #expect(throws: Foley.Error.aspect) { try bar(aspect: aspect, count: 1) }
        }
        #expect(throws: Foley.Error.plate(.count)) { try bar(aspect: 0.2, count: .max) }
    }

    @Test func `A foot of no weight at all, or grains past counting, are refused`() {
        var step = Foley.Step(weight: 1)
        step.weight = .nan
        #expect(throws: Foley.Error.grains) { try step.pressures(interval: Self.interval) }
        step.weight = 1
        step.ground.most = .max
        #expect(throws: Foley.Error.grains) { try step.pressures(interval: Self.interval) }
    }

    @Test func `Ground with fewer grains at most than at least gives fewer to a heavier foot`() throws {
        var step = Foley.Step(weight: 1)
        step.ground.fewest = 24
        step.ground.most = 6
        let turned = try step.pressures(interval: Self.interval)
        step.ground.fewest = 6
        #expect(try step.pressures(interval: Self.interval) == turned)
    }

    @Test func `A stone that never springs back sounds to the end`() throws {
        var step = Foley.Step(weight: 1)
        step.ground.elastic = Contact.Elastic(young: Modulus.Young.pascals(0), poisson: Strain.Ratio.amount(0))
        #expect(try step.pressures(interval: Self.interval).count == 12_000)
    }

    @Test(arguments: [0, -1, .nan])
    func `A strip whose grains do not follow each other is refused`(metres: Double) {
        var match = Self.match
        match.spacing = Space.Physical.metres(metres)
        #expect(throws: Foley.Error.spacing) { try match.pressures(interval: Self.interval) }
    }

    static func knocked(_ grains: UInt = 4, depths: [Double], speeds: [Double]) throws -> [Double] {
        var step = Foley.Step(weight: 0.5, seed: 7)
        step.ground.fewest = Cardinal(grains)
        step.ground.most = Cardinal(grains)
        var out = [Double](repeating: 0, count: depths.count)
        try step.knock(into: &out, depths: depths, speeds: speeds, interval: 1 / Self.rate, distance: 1)
        return out
    }

    @Test func `A foot already down at the first sample knocks the grit there`() throws {
        let heard = try Self.knocked(depths: [Double](repeating: 1e-4, count: 480), speeds: [Double](repeating: 0.4, count: 480))
        #expect(heard[0] != 0)
        #expect(Self.rms(heard.suffix(240)) == 0)
    }

    @Test func `A foot that does not sink on, or does not sink at all, knocks no grit`() throws {
        let still = [Double](repeating: 0, count: 480)
        #expect(try Self.knocked(depths: [Double](repeating: 1e-4, count: 480), speeds: still) == still)
        #expect(try Self.knocked(depths: still, speeds: [Double](repeating: 0.4, count: 480)) == still)
    }

    @Test func `A grain hit at twice the speed is pushed twice as hard`() throws {
        let depths = (0..<4_800).map { Double($0) * 1e-6 }
        func push(_ speed: Double) throws -> Double {
            try Self.knocked(1, depths: depths, speeds: [Double](repeating: speed, count: 4_800)).reduce(0, +)
        }
        let once = try push(0.4)
        #expect(once != 0)
        #expect(abs(try push(0.8) / once - 2) < 1e-9)
    }

    @Test func `A mode is heard above 20 Hz and below half the rate`() {
        #expect(!Foley.hears(20, every: 0.001))
        #expect(Foley.hears(20.5, every: 0.001))
        #expect(Foley.hears(499, every: 0.001))
        #expect(!Foley.hears(500, every: 0.001))
    }

    @Test func `Samples too far apart for every mode are silent`() throws {
        let interval = Time.Duration.seconds(0.05)
        let body = Self.floorboard
        #expect(try body.pressures([(Time.Duration.seconds(0), body.slammed())], count: 4, interval: interval).allSatisfy { $0 == .zero })
        #expect(try Self.match.scrape(count: 4, interval: 0.05, distance: Space.Physical.metres(1), seed: 0) == [0, 0, 0, 0])
    }

    @Test func `A mode that never falls is left out`() {
        var out = [Double](repeating: 0, count: 8)
        Foley.Body.ring(into: &out, from: 0, amplitude: Complex.Number(1, 0), omega: 1, sigma: 0, step: 0.1)
        #expect(out == [Double](repeating: 0, count: 8))
    }

    @Test func `A body open on both faces loses twice as much to the air as one open on one`() throws {
        func panel(faces: Cardinal) throws -> Foley.Body {
            try Foley.Body(
                length: Space.Physical.metres(0.3),
                width: Space.Physical.metres(0.2),
                thickness: Space.Physical.metres(0.002),
                material: .steel,
                edge: .supported,
                faces: faces,
                cells: (columns: 6, rows: 4),
                count: 1
            )
        }
        let (one, both) = (try panel(faces: 1), try panel(faces: 2))
        let mode = try #require(one.modes.first)
        #expect(one.radiation(mode) > 0)
        #expect(abs(both.radiation(mode) / one.radiation(mode) - 2) < 1e-12)
    }

    @Test func `A slender bar is cut finer along its length than a wide one`() throws {
        func bar(aspect: Double) throws -> Foley.Body {
            try Foley.Body.bar(of: .steel, length: Space.Physical.metres(0.05), aspect: aspect, ringing: Frequency.hertz(2_400), count: 2)
        }
        let (slender, wide) = (try bar(aspect: 0.2), try bar(aspect: 0.5))
        #expect(slender.columns == 18 && slender.rows == 4)
        #expect(wide.columns == 10 && wide.rows == 5)
    }

    @Test func `A bar asked for no bending mode keeps its trial thickness`() throws {
        let bar = try Foley.Body.bar(of: .steel, length: Space.Physical.metres(0.05), ringing: Frequency.hertz(2_400), count: 0)
        #expect(bar.bending.isEmpty)
        #expect(abs(bar.thickness.underlying - 0.000_05) < 1e-12)
    }

    @Test func `A swing stands still before it starts and once it ends`() {
        let swing = Self.swing(peak: 20)
        for seconds in [-0.1, 0, 0.5, 0.6] {
            #expect(swing.speed(at: Time.Duration.seconds(seconds)) == .zero)
        }
        #expect(swing.speed(at: Time.Duration.seconds(0.25)) == Velocity.amount(20))
    }

    @Test func `A swing at one speed throughout sounds from its first samples`() throws {
        var swing = Self.swing(peak: 20)
        swing.shape = 0
        #expect(try swing.pressures(interval: Self.interval).prefix(32).contains { $0.underlying.magnitude > 1e-6 })
    }

    @Test func `A grain is pushed as hard wherever between two samples it is hit`() throws {
        func push(_ depth: (Double) -> Double) throws -> Double {
            let depths = (0..<480).map { depth(Double($0)) }
            return try Self.knocked(1, depths: depths, speeds: [Double](repeating: 0.4, count: 480)).reduce(0, +)
        }
        let even = try push { $0 * 1e-6 }
        let bent = try push { $0 * $0 * 1e-8 }
        #expect(even != 0)
        #expect(abs(bent / even - 1) < 1e-9)
    }

    @Test func `A body of the shelf whose modes were not found gives the plate's error`() {
        #expect(throws: Acoustics.Plate.Error.count) { try Foley.Body.Preset.solved(.failure(.count)) }
    }
}
