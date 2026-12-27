internal import Acoustics_Resonator
internal import Acoustics_Striker
internal import Numeric

extension Foley {
    public struct Body: Sendable {
        public let length: Space::Space.Length<Space.Physical, Double>
        public let width: Space::Space.Length<Space.Physical, Double>
        public let thickness: Space::Space.Length<Space.Physical, Double>
        public let material: Material
        public let faces: Cardinal
        public let columns: UInt16
        public let rows: UInt16
        public let air: Acoustics.Air
        public let modes: [Acoustics.Plate.Mode]

        public init(
            length: Space::Space.Length<Space.Physical, Double>,
            width: Space::Space.Length<Space.Physical, Double>,
            thickness: Space::Space.Length<Space.Physical, Double>,
            material: Material,
            edge: Acoustics.Plate.Edge,
            faces: Cardinal = 2,
            cells: (columns: UInt16, rows: UInt16),
            count: Cardinal,
            air: Acoustics.Air = .room
        ) throws(Acoustics.Plate.Error) {
            self.length = length
            self.width = width
            self.thickness = thickness
            self.material = material
            self.faces = faces
            self.columns = cells.columns
            self.rows = cells.rows
            self.air = air
            let a = length.underlying
            let b = width.underlying
            let mesh = Mesh<Point<2, Double>>(columns: Cardinal(cells.columns), rows: Cardinal(cells.rows)) { column, row in
                Point<2, Double>(
                    x: a * Double(Int(bitPattern: column)) / Double(cells.columns),
                    y: b * Double(Int(bitPattern: row)) / Double(cells.rows)
                )
            }
            let plate = Acoustics.Plate(mesh: mesh, thickness: thickness, material: material.plate, edge: edge)
            self.modes = try Acoustics.Plate.Modes(plate, count: count, air: air).elements
        }
    }
}

extension Foley.Body {
    public func vertex(along: Double, across: Double) throws(Foley.Error) -> Ordinal {
        guard
            let column = UInt16(exactly: (Swift.min(Swift.max(along, 0), 1) * Double(columns)).rounded()),
            let row = UInt16(exactly: (Swift.min(Swift.max(across, 0), 1) * Double(rows)).rounded())
        else { throw .place }
        return vertex(column: column, row: row)
    }

    func vertex(column: UInt16, row: UInt16) -> Ordinal {
        Ordinal(UInt(row) * (UInt(columns) + 1) + UInt(column))
    }

    static func reach(of mode: Acoustics.Plate.Mode, at vertex: Ordinal) -> Double {
        guard let index = Int(exactly: vertex), index < mode.shape.count else { return 0 }
        return mode.shape[index]
    }

    public var mass: Mass.Value<Double> {
        Mass.kilograms(material.plate.density.underlying * length.underlying * width.underlying * thickness.underlying)
    }

    public func struck(
        at vertex: Ordinal,
        by striker: Foley.Striker,
        speed: Velocity.Value<Double>
    ) -> Foley.Strike {
        let contact = Contact.hertz(radius: striker.radius, between: striker.elastic, and: material.elastic)
        let body = mass.underlying
        let m = striker.mass.underlying * body / (striker.mass.underlying + body)
        let v = speed.underlying
        let modulus = striker.elastic.contact(with: material.elastic).underlying
        let deepest = Double.math.pow(15 * m * v * v / (16 * modulus * striker.radius.underlying.squareRoot()), 0.4)
        let highest = modes.lazy.map { $0.frequency.underlying }.max() ?? 0
        let dt = Swift.min(2.94 * deepest / v / 400, 0.02 / highest)
        let resonances = modes.map { mode in
            Acoustics.Resonator.Mode(
                frequency: Frequency.hertz(Swift.max(mode.frequency.underlying, 0)),
                decay: Decay.amount(0),
                mass: mode.mass,
                reach: Self.reach(of: mode, at: vertex)
            )
        }
        var resonator = Acoustics.Resonator(resonances, every: Time.Duration.amount(dt))
        resonator.strike(with: Acoustics.Striker(mass: striker.mass, contact: contact), at: speed)
        var before = resonator.displacements.map { $0.underlying }
        var now = before
        var steps = 0
        var pressed = false
        while steps < 1_000_000 {
            before = now
            resonator.advance()
            now = resonator.displacements.map { $0.underlying }
            steps += 1
            if resonator.touching { pressed = true } else if pressed { break }
        }
        let t = Double(steps) * dt
        let rings = zip(modes, zip(before, now)).map { mode, moved -> Complex.Number<Double> in
            let (before, now) = moved
            let omega = 2 * Double.pi * Swift.max(mode.frequency.underlying, 0)
            let speed = Complex.Number((now - before) / dt, omega * now)
            return speed * Complex.Number(Double.math.cos(omega * t), -Double.math.sin(omega * t))
        }
        return Foley.Strike(duration: Time.Duration.amount(t), rings: rings)
    }
}

extension Foley.Body {
    public func radiation(_ mode: Acoustics.Plate.Mode) -> Double {
        let omega = 2 * Double.pi * mode.frequency.underlying
        let surface = material.plate.density.underlying * thickness.underlying
        return Double(UInt(faces)) * air.density.underlying * air.speed.underlying * mode.efficiency / (omega * surface)
    }

    public func gain(_ mode: Acoustics.Plate.Mode, at distance: Space::Space.Length<Space.Physical, Double>) -> Double {
        let rc = air.density.underlying * air.speed.underlying
        let surface = material.plate.density.underlying * thickness.underlying
        let share = Double(UInt(faces)) * mode.efficiency * mode.mass.underlying / (4 * Double.pi * surface)
        return rc * share.squareRoot() / distance.underlying
    }

    public func pressures(
        _ strikes: [(time: Time.Duration.Value<Double>, strike: Foley.Strike)],
        count: Cardinal,
        interval: Time.Duration.Value<Double>,
        distance: Space::Space.Length<Space.Physical, Double> = Space.Physical.metres(1)
    ) throws(Foley.Error) -> [Pressure.Value<Double>] {
        guard let count = Int(exactly: count) else { throw .count }
        guard interval.underlying > 0 else { throw .interval }
        guard strikes.allSatisfy({ $0.time.underlying.isFinite }) else { throw .time }
        let dt = interval.underlying
        let eta = material.loss.underlying
        var out = [Double](repeating: 0, count: count)
        for (index, mode) in modes.enumerated() {
            let f = mode.frequency.underlying
            guard Foley.hears(f, every: dt) else { continue }
            let omega = 2 * Double.pi * f
            let sigma = Double.pi * f * (eta + radiation(mode))
            let g = gain(mode, at: distance)
            for (time, strike) in strikes {
                guard index < strike.rings.count else { throw .rings }
                let ring = strike.rings[index]
                Self.ring(into: &out, from: time.underlying, amplitude: Complex.Number(g * ring.real.value, g * ring.imaginary.value), omega: omega, sigma: sigma, step: dt)
            }
        }
        return out.map { Pressure.pascals($0) }
    }

    static func ring(
        into out: inout [Double],
        from time: Double,
        amplitude: Complex.Number<Double>,
        omega: Double,
        sigma: Double,
        step dt: Double
    ) {
        let first = Swift.max((time / dt).rounded(.up), 0)
        let count = Double(out.count)
        guard sigma > 0 else { return }
        let lasting = ((120 / 8.686 / sigma) / dt).rounded(.down) + 1
        guard let start = Int(exactly: first), let end = Int(exactly: Swift.min(first + lasting, count)) else { return }
        let offset = first * dt - time
        let decay = Double.math.exp(-sigma * offset)
        let c0 = Double.math.cos(omega * offset)
        let s0 = Double.math.sin(omega * offset)
        var zr = decay * (amplitude.real.value * c0 - amplitude.imaginary.value * s0)
        var zi = decay * (amplitude.real.value * s0 + amplitude.imaginary.value * c0)
        let fade = Double.math.exp(-sigma * dt)
        let tr = fade * Double.math.cos(omega * dt)
        let ti = fade * Double.math.sin(omega * dt)
        var position = start
        while position >= 0, position < out.count, position < end {
            out[position] += zr
            (zr, zi) = (zr * tr - zi * ti, zr * ti + zi * tr)
            position &+= 1
        }
    }
}

extension Foley.Body {
    public static func floorboard() throws(Acoustics.Plate.Error) -> Self {
        try Preset.solved(Preset.floorboard)
    }

    public static func door() throws(Acoustics.Plate.Error) -> Self {
        try Preset.solved(Preset.door)
    }

    public static func bar(
        of material: Foley.Material,
        length: Space::Space.Length<Space.Physical, Double>,
        aspect: Double = 1.0 / 6,
        ringing frequency: Frequency.Value<Double>,
        count: Cardinal = 16
    ) throws(Foley.Error) -> Self {
        let columns: UInt16 = aspect < 0.5 ? 18 : 10
        guard let rows = UInt16(exactly: Swift.max((Double(columns) * aspect).rounded(), 2)) else { throw .aspect }
        func solved(_ thickness: Double) throws(Foley.Error) -> Self {
            do throws(Acoustics.Plate.Error) {
                return try Self(
                    length: length,
                    width: Space.Physical.metres(length.underlying * aspect),
                    thickness: Space.Physical.metres(thickness),
                    material: material,
                    edge: .free,
                    cells: (columns: columns, rows: rows),
                    count: count.add.saturating(3)
                )
            } catch {
                throw .plate(error)
            }
        }
        let trial = 0.001 * length.underlying
        let first = try solved(trial)
        guard let lowest = first.bending.first?.frequency.underlying else { return first }
        return try solved(trial * frequency.underlying / lowest)
    }

    public var bending: [Acoustics.Plate.Mode] { modes.filter { $0.frequency.underlying > 1 } }
}

extension Foley.Body {
    public func pressures(
        _ strike: Foley.Strike,
        after delay: Time.Duration.Value<Double> = Time.Duration.seconds(0),
        lasting duration: Time.Duration.Value<Double>,
        interval: Time.Duration.Value<Double>
    ) throws(Foley.Error) -> [Pressure.Value<Double>] {
        let count = try Foley.samples(duration, every: interval, rounded: .down)
        return try pressures([(time: delay, strike: strike)], count: Cardinal(UInt(bitPattern: count)), interval: interval)
    }

    static func tread(_ columns: UInt16) -> UInt16 {
        columns / 5 * 2 + (columns % 5 * 4 + 5) / 10
    }

    public func slammed() -> Foley.Strike {
        struck(at: vertex(column: columns / 2 + columns % 2, row: rows), by: .frame, speed: Velocity.amount(1.5))
    }

    public func trodden(weight: Double) -> Foley.Strike {
        struck(at: vertex(column: Self.tread(columns), row: rows / 2 + rows % 2), by: .foot(weight: weight), speed: Velocity.amount(0.5))
    }
}

extension Foley.Body: Swift.Equatable {}
extension Foley.Body: Swift.Hashable {}
