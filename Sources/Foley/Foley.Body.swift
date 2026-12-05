internal import Acoustics_Resonator
internal import Acoustics_Striker
internal import Numeric

extension Foley {
    /// A rectangular body that is struck: a board, a door's leaf, a bar or a plate, with its bending modes computed
    /// once by swift-acoustics-plate and kept.
    ///
    /// The body lies in the x–y plane with a corner at the origin, its length along x and its material's first
    /// axis with it. Its mesh is `columns` × `rows` quadrilaterals, the vertices numbered row by row.
    public struct Body: Sendable {
        public let length: Space::Space.Length<Space.Physical, Double>
        public let width: Space::Space.Length<Space.Physical, Double>
        public let thickness: Space::Space.Length<Space.Physical, Double>
        public let material: Material
        /// How many faces radiate: 2 for a body in free air, 1 for a floor or a panel whose back is closed.
        public let faces: Int
        public let columns: Int
        public let rows: Int
        public let air: Acoustics.Air
        /// The lowest modes, lowest first; a free body's first three are its rigid motions.
        public let modes: [Acoustics.Plate.Mode]

        /// The body's `count` lowest modes, its outline held as `edge`.
        public init(
            length: Space::Space.Length<Space.Physical, Double>,
            width: Space::Space.Length<Space.Physical, Double>,
            thickness: Space::Space.Length<Space.Physical, Double>,
            material: Material,
            edge: Acoustics.Plate.Edge,
            faces: Cardinal = 2,
            cells: (columns: Int, rows: Int),
            count: Cardinal,
            air: Acoustics.Air = .room
        ) throws(Acoustics.Plate.Error) {
            self.length = length
            self.width = width
            self.thickness = thickness
            self.material = material
            self.faces = Int(bitPattern: faces)
            self.columns = cells.columns
            self.rows = cells.rows
            self.air = air
            let a = length.underlying
            let b = width.underlying
            let mesh = Mesh<Point<2, Double>>(columns: Cardinal(UInt(cells.columns)), rows: Cardinal(UInt(cells.rows))) { column, row in
                Point<2, Double>(
                    x: a * Double(Int(bitPattern: column)) / Double(cells.columns),
                    y: b * Double(Int(bitPattern: row)) / Double(cells.rows)
                )
            }
            let plate = Acoustics.Plate(mesh: mesh, thickness: thickness, material: material.plate, edge: edge)
            self.modes = try Acoustics.Plate.Modes.init(plate, count: Cardinal(UInt(Int(bitPattern: count))), air: air).elements
        }
    }
}

extension Foley.Body {
    /// The mesh vertex nearest the point `along` the length and `across` the width, each a share from 0 to 1.
    public func vertex(along: Double, across: Double) -> Ordinal {
        let column = Int((Swift.min(Swift.max(along, 0), 1) * Double(columns)).rounded())
        let row = Int((Swift.min(Swift.max(across, 0), 1) * Double(rows)).rounded())
        return Ordinal(UInt(row * (columns + 1) + column))
    }

    /// The body's whole mass.
    public var mass: Mass.Value<Double> {
        Mass.kilograms(material.plate.density.underlying * length.underlying * width.underlying * thickness.underlying)
    }

    /// The body struck at `vertex` by `striker` arriving at `speed`, followed through the contact.
    ///
    /// - The contact is Hertz's, F = (4/3) E* √R δ^(3/2), between the striker's part of `radius` and the body's
    ///   surface (`Contact.hertz`; Johnson 1985, *Contact Mechanics*, eq. 4.23).
    /// - Every mode is a resonance of its frequency and modal mass that the strike moves by its shape at `vertex`
    ///   (a free body's rigid motions too, so a light body gives way). swift-acoustics-resonator steps them with
    ///   the striker every 1/400 of Hertz's contact time 2.94 δ*/v, δ* = (15 m v² / (16 E* √R))^(2/5) with m
    ///   the striker and body's reduced mass (Johnson 1985, §11.1), or finer where a mode needs it, until the
    ///   striker has let go.
    /// - What each mode is left with is read from its displacement and speed at that step.
    public func struck(
        at vertex: Ordinal,
        by striker: Foley.Striker,
        speed: Velocity.Value<Double>
    ) -> Foley.Strike {
        let vertex = Int(bitPattern: vertex)
        let contact = Contact.hertz(radius: striker.radius, between: striker.elastic, and: material.elastic)
        let body = mass.underlying
        let m = striker.mass.underlying * body / (striker.mass.underlying + body)
        let v = speed.underlying
        let modulus = striker.elastic.contact(with: material.elastic).underlying
        let deepest = Double.math.pow(15 * m * v * v / (16 * modulus * striker.radius.underlying.squareRoot()), 0.4)
        let highest = modes.map { $0.frequency.underlying }.max() ?? 0
        let dt = Swift.min(2.94 * deepest / v / 400, highest > 0 ? 0.02 / highest : .infinity)
        let resonances = modes.map { mode in
            Acoustics.Resonator.Mode(
                frequency: Frequency.hertz(Swift.max(mode.frequency.underlying, 0)),
                decay: Decay.amount(0),
                mass: mode.mass,
                reach: vertex < mode.shape.count ? mode.shape[vertex] : 0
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
        let rings = modes.indices.map { index -> Complex.Number<Double> in
            let omega = 2 * Double.pi * Swift.max(modes[index].frequency.underlying, 0)
            let speed = Complex.Number((now[index] - before[index]) / dt, omega * now[index])
            return speed * Complex.Number(Double.math.cos(omega * t), -Double.math.sin(omega * t))
        }
        return Foley.Strike(duration: Time.Duration.amount(t), rings: rings)
    }
}

extension Foley.Body {
    /// The loss factor a mode has from radiating out of the body's faces, faces × ρ₀ c σ / (ω ρ h)
    /// (Cremer, Heckl and Petersson 2005, *Structure-Borne Sound*, §7.4, there for both faces).
    public func radiation(_ mode: Acoustics.Plate.Mode) -> Double {
        let omega = 2 * Double.pi * mode.frequency.underlying
        let surface = material.plate.density.underlying * thickness.underlying
        return Double(faces) * air.density.underlying * air.speed.underlying * mode.efficiency / (omega * surface)
    }

    /// The pressure amplitude `distance` away, spread evenly over a sphere, per unit of a mode's speed at its
    /// largest deflection.
    ///
    /// The body's mean square shape is M / (ρ h S), M the modal mass, so a mode at speed V moves the surface at a
    /// root mean square amplitude V √(M / ρ h S). Each face radiates ½ ρ₀ c σ S times its square, and spread
    /// over a sphere this is an amplitude ρ₀ c V √(faces σ M / (4π ρ h)) / r, as swift-acoustics-fracture's
    /// shards radiate.
    public func gain(_ mode: Acoustics.Plate.Mode, at distance: Space::Space.Length<Space.Physical, Double>) -> Double {
        let rc = air.density.underlying * air.speed.underlying
        let surface = material.plate.density.underlying * thickness.underlying
        let share = Double(faces) * mode.efficiency * mode.mass.underlying / (4 * Double.pi * surface)
        return rc * share.squareRoot() / distance.underlying
    }

    /// The sound pressure `distance` from the body, one value each `interval` over `count` intervals, from time
    /// zero, for `strikes` each at its time.
    ///
    /// A mode left at complex speed U at t₀ moves at Re(U e^(iω(t−t₀))) e^(−σ(t−t₀)), σ = π f (η + η_rad), and its
    /// pressure is `gain` times that. Rigid motions, modes below 20 Hz and modes at or above half the sampling rate
    /// are left out; each is followed until it has fallen 120 dB. Free air: no floor reflection and no room.
    public func pressures(
        _ strikes: [(time: Time.Duration.Value<Double>, strike: Foley.Strike)],
        count: Cardinal,
        interval: Time.Duration.Value<Double>,
        distance: Space::Space.Length<Space.Physical, Double> = Space.Physical.metres(1)
    ) -> [Pressure.Value<Double>] {
        let count = Int(bitPattern: count)
        let dt = interval.underlying
        let eta = material.loss.underlying
        var out = [Double](repeating: 0, count: count)
        for (index, mode) in modes.enumerated() {
            let f = mode.frequency.underlying
            guard f > 20, f * dt < 0.5 else { continue }
            let omega = 2 * Double.pi * f
            let sigma = Double.pi * f * (eta + radiation(mode))
            let g = gain(mode, at: distance)
            for (time, strike) in strikes {
                let ring = strike.rings[index]
                Self.ring(into: &out, from: time.underlying, amplitude: Complex.Number(g * ring.real.value, g * ring.imaginary.value), omega: omega, sigma: sigma, step: dt)
            }
        }
        return out.map { Pressure.pascals($0) }
    }

    /// Adds Re((re + i im) e^(iω(t − t₀))) e^(−σ(t − t₀)) from t₀ on, by a rotation each step.
    static func ring(
        into out: inout [Double],
        from time: Double,
        amplitude: Complex.Number<Double>,
        omega: Double,
        sigma: Double,
        step dt: Double
    ) {
        let count = out.count
        let start = Swift.max(Int((time / dt).rounded(.up)), 0)
        guard start < count, sigma > 0 else { return }
        let offset = Double(start) * dt - time
        let length = Swift.min(count - start, Int((120 / 8.686 / sigma) / dt) + 1)
        let decay = Double.math.exp(-sigma * offset)
        let c0 = Double.math.cos(omega * offset)
        let s0 = Double.math.sin(omega * offset)
        var zr = decay * (amplitude.real.value * c0 - amplitude.imaginary.value * s0)
        var zi = decay * (amplitude.real.value * s0 + amplitude.imaginary.value * c0)
        let fade = Double.math.exp(-sigma * dt)
        let tr = fade * Double.math.cos(omega * dt)
        let ti = fade * Double.math.sin(omega * dt)
        var j = 0
        while j < length {
            out[start + j] += zr
            (zr, zi) = (zr * tr - zi * ti, zr * ti + zi * tr)
            j += 1
        }
    }
}

extension Foley.Body {
    /// A floorboard: Douglas-fir, 1.2 m between joists, 140 mm wide and 22 mm thick, simply supported on its
    /// outline and radiating from its top face only (chosen: a common tongue-and-groove board). 48 modes.
    public static func floorboard() throws(Acoustics.Plate.Error) -> Self {
        try Self(
            length: Space.Physical.metres(1.2),
            width: Space.Physical.metres(0.14),
            thickness: Space.Physical.metres(0.022),
            material: .douglasFir,
            edge: .supported,
            faces: 1,
            cells: (columns: 40, rows: 4),
            count: 48
        )
    }

    /// A door's leaf: Douglas-fir, 2.0 × 0.8 m, 40 mm thick, free on its outline, both faces radiating (chosen:
    /// a plain board door hung on two hinges, the hinges left out). 40 modes.
    public static func door() throws(Acoustics.Plate.Error) -> Self {
        try Self(
            length: Space.Physical.metres(2.0),
            width: Space.Physical.metres(0.8),
            thickness: Space.Physical.metres(0.04),
            material: .douglasFir,
            edge: .free,
            cells: (columns: 20, rows: 8),
            count: 40
        )
    }

    /// A free bar of `material`, `length` long and a sixth as wide, so thick that its first bending mode rings at
    /// `frequency`: a clock's pallet, a scissor blade, a chime's bar or a bell's plate.
    ///
    /// A thin plate's frequencies grow in proportion to its thickness (Leissa 1969, *Vibration of Plates*,
    /// NASA SP-160, ch. 1), so the bar is solved once at a thousandth of its length, its thickness scaled by the
    /// ratio, and solved again at that thickness. `aspect` is the width over the length.
    public static func bar(
        of material: Foley.Material,
        length: Space::Space.Length<Space.Physical, Double>,
        aspect: Double = 1.0 / 6,
        ringing frequency: Frequency.Value<Double>,
        count: Cardinal = 16
    ) throws(Acoustics.Plate.Error) -> Self {
        let columns = aspect < 0.5 ? 18 : 10
        let rows = Swift.max(Int((Double(columns) * aspect).rounded()), 2)
        func solved(_ thickness: Double) throws(Acoustics.Plate.Error) -> Self {
            try Self(
                length: length,
                width: Space.Physical.metres(length.underlying * aspect),
                thickness: Space.Physical.metres(thickness),
                material: material,
                edge: .free,
                cells: (columns: columns, rows: rows),
                count: count + 3
            )
        }
        let trial = 0.001 * length.underlying
        let first = try solved(trial)
        guard let lowest = first.bending.first?.frequency.underlying, lowest > 0 else { return first }
        return try solved(trial * frequency.underlying / lowest)
    }

    /// The modes that bend, above a free body's rigid motions: every mode above 1 Hz.
    public var bending: [Acoustics.Plate.Mode] { modes.filter { $0.frequency.underlying > 1 } }
}

extension Foley.Body {
    /// The body struck once, `delay` in, as it is heard a metre away for `duration`, one value each `interval`.
    public func pressures(
        _ strike: Foley.Strike,
        after delay: Time.Duration.Value<Double> = Time.Duration.seconds(0),
        lasting duration: Time.Duration.Value<Double>,
        interval: Time.Duration.Value<Double>
    ) -> [Pressure.Value<Double>] {
        pressures([(time: delay, strike: strike)], count: Cardinal(UInt(duration.underlying / interval.underlying)), interval: interval)
    }

    /// A door's leaf slammed on its frame at 1.5 m/s, its free edge first (chosen).
    public func slammed() -> Foley.Strike {
        struck(at: vertex(along: 0.5, across: 1), by: .frame, speed: Velocity.amount(1.5))
    }

    /// A board trodden on at 0.5 m/s by a foot of `weight`, near its middle (chosen).
    public func trodden(weight: Double) -> Foley.Strike {
        struck(at: vertex(along: 0.4, across: 0.5), by: .foot(weight: weight), speed: Velocity.amount(0.5))
    }
}
