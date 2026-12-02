internal import Numeric
internal import Threefry

extension Foley {
    /// A match struck on its box and catching: the head's friction along the striking strip, ringing the box's
    /// side, then the flare of the head as it burns.
    ///
    /// The friction is heard as roughness noise, the sum of the knocks of the asperities sliding past each other
    /// (Akay 2002, J. Acoust. Soc. Am. 111, 1525–1548). The head rides over the strip's grains, one every
    /// `spacing` of its travel, met at intervals drawn from an exponential law (a Poisson process). Each grain's
    /// slope lifts the head and the side takes it back: an impulse of the head's mass times the speed the slope
    /// gives it, 2 m v s, s drawn from an exponential law about `slope`. How hard the head is pressed rises and
    /// falls as sin(π t / stroke), and the impulses with it. The side's modes take each impulse by their shape
    /// where the head is, ring and radiate as a struck `Foley.Body` does (`Foley.Body.pressures`).
    ///
    /// The flare: the head's heat release rises over `rise` to `heat.peak` as it ignites at the end of the stroke,
    /// then falls with time constant `fall` to the match's steady flame, `heat.steady`. Its gas leaves at a speed
    /// that grows as the cube root of the heat release, a buoyant plume's (Morton, Taylor and Turner 1956, Proc. R.
    /// Soc. A 234, 1–23), to `flow` at the peak, and the flame (`Acoustics.Turbulence.Flame`) radiates.
    public struct Match: Sendable {
        /// The box's striking side.
        public let box: Foley.Body
        /// The mass of the head and the stick behind it, as the strip's grains lift it.
        public var head: Mass.Value<Double>
        /// The mean slope of the strip's grains where the head meets them.
        public var slope: Double
        /// How far apart the strip's grains are along the stroke.
        public var spacing: Space::Space.Length<Space.Physical, Double>
        /// How fast the head is drawn along the strip.
        public var speed: Velocity.Value<Double>
        /// How long the head is on the strip; N rises and falls as sin(π t / stroke) over it.
        public var stroke: Time.Duration.Value<Double>
        public var flame: Acoustics.Turbulence.Flame
        public var heat: (peak: Power.Value<Double>, steady: Power.Value<Double>)
        public var rise: Time.Duration.Value<Double>
        public var fall: Time.Duration.Value<Double>
        /// The speed of the flame's gas at the peak of its heat release.
        public var flow: Velocity.Value<Double>
        public var air: Acoustics.Air
    }
}

extension Foley.Match {
    /// A match struck once on a common box.
    ///
    /// All chosen, as typical rather than measured:
    /// - the box's side: paperboard 53 × 16 mm and 0.6 mm thick, held on its outline by the box's folds, both
    ///   faces radiating; 24 modes (`Foley.Material.paperboard`);
    /// - the stroke: a head and stick of 0.1 g, grains 0.1 mm apart with a mean slope of 0.01 where the head
    ///   meets them, drawn at 0.8 m/s for 60 ms, so 48 mm along;
    /// - the flare: 1.5 mm jets (the pores the burning head throws its gas from), flickering by 25 %, heat release
    ///   rising over 15 ms to 60 W and falling with a time constant of 0.15 s to a steady 20 W; the gas at 6 m/s
    ///   at the peak.
    public init() throws(Acoustics.Plate.Error) {
        try self.init(
            box: Foley.Body(
                length: Space.Physical.metres(0.053),
                width: Space.Physical.metres(0.016),
                thickness: Space.Physical.metres(0.000_6),
                material: .paperboard,
                edge: .supported,
                cells: (columns: 30, rows: 9),
                count: 24
            )
        )
    }

    /// A match struck on `box`, with the stroke and flare of `init()`.
    public init(box: Foley.Body) {
        self.box = box
        self.head = Mass.kilograms(0.000_1)
        self.slope = 0.01
        self.spacing = Space.Physical.metres(0.000_1)
        self.speed = Velocity.amount(0.8)
        self.stroke = Time.Duration.seconds(0.06)
        self.flame = Acoustics.Turbulence.Flame(
            jet: Acoustics.Turbulence.Jet(diameter: Space.Physical.metres(0.001_5)),
            flicker: 0.25
        )
        self.heat = (peak: Power.watts(60), steady: Power.watts(20))
        self.rise = Time.Duration.seconds(0.015)
        self.fall = Time.Duration.seconds(0.15)
        self.flow = Velocity.amount(6)
        self.air = .room
    }

    /// How long a strike sounds: 0.8 s from the head's first touch.
    public static var length: Time.Duration.Value<Double> { Time.Duration.seconds(0.8) }

    /// The sound pressure at `distance`, one value each `interval` for `Foley.Match.length`: the head touches the
    /// strip 5 ms in and catches as it leaves it.
    public func pressures(
        interval: Time.Duration.Value<Double>,
        distance: Space::Space.Length<Space.Physical, Double> = Space.Physical.metres(1),
        seed: UInt64 = 0
    ) -> [Pressure.Value<Double>] {
        let dt = interval.underlying
        let count = Int((Self.length.underlying / dt).rounded(.up))
        var out = scrape(count: count, interval: dt, distance: distance, seed: seed)
        let flare = self.flare(count: count, interval: interval, distance: distance, seed: seed)
        var index = 0
        while index < count {
            out[index] += flare[index]
            index += 1
        }
        return out.map { Pressure.pascals($0) }
    }
}

extension Foley.Match {
    /// When the head touches the strip, and when it catches.
    var touch: Double { 0.005 }
    var ignition: Double { touch + stroke.underlying }

    /// The head's friction ringing the box's side.
    ///
    /// The grains are met at intervals drawn from an exponential law of mean `spacing` / v. An impulse J met where a mode's shape is s gives that mode a speed J s / M, M its modal mass, which then
    /// rings at Re(J s / M e^((iω − σ)(t − t₀))), σ = π f (η + η_rad), its pressure `box.gain` times that.
    func scrape(
        count: Int,
        interval dt: Double,
        distance: Space::Space.Length<Space.Physical, Double>,
        seed: UInt64
    ) -> [Double] {
        var draws = Threefry.Generator(key: Threefry.Key(seed: seed), stream: 0x6D61_7463)
        let v = speed.underlying
        let mean = spacing.underlying / v
        let duration = stroke.underlying
        var hits: [(time: Double, impulse: Double, vertex: Int)] = []
        var t = -mean * Double.math.log(1 - draws.unit(as: Double.self))
        while t < duration {
            let share = t / duration
            let pressed = Double.math.sin(Double.pi * share)
            let lift = slope * -Double.math.log(1 - draws.unit(as: Double.self))
            let impulse = 2 * head.underlying * v * lift * pressed
            hits.append((touch + t, impulse, Int(bitPattern: box.vertex(along: 0.05 + 0.9 * share, across: 0.5))))
            t += -mean * Double.math.log(1 - draws.unit(as: Double.self))
        }
        var out = [Double](repeating: 0, count: count)
        let eta = box.material.loss.underlying
        for mode in box.modes {
            let f = mode.frequency.underlying
            guard f > 20, f * dt < 0.5 else { continue }
            let omega = 2 * Double.pi * f
            let sigma = Double.pi * f * (eta + box.radiation(mode))
            let g = box.gain(mode, at: distance) / mode.mass.underlying
            let fade = Double.math.exp(-sigma * dt)
            let tr = fade * Double.math.cos(omega * dt)
            let ti = fade * Double.math.sin(omega * dt)
            var zr = 0.0
            var zi = 0.0
            var next = 0
            var index = 0
            while index < count {
                (zr, zi) = (zr * tr - zi * ti, zr * ti + zi * tr)
                let now = Double(index) * dt
                while next < hits.count, hits[next].time <= now {
                    let hit = hits[next]
                    let shape = hit.vertex < mode.shape.count ? mode.shape[hit.vertex] : 0
                    let late = now - hit.time
                    let decay = Double.math.exp(-sigma * late)
                    let amplitude = g * hit.impulse * shape * decay
                    zr += amplitude * Double.math.cos(omega * late)
                    zi += amplitude * Double.math.sin(omega * late)
                    next += 1
                }
                out[index] += zr
                index += 1
            }
        }
        return out
    }

    /// The mean heat release `time` after the head touches the strip: nothing before it catches, then
    /// steady + (peak − steady) e^(−s / fall) times (1 − e^(−s / rise)), s the time since it caught.
    public func release(at time: Time.Duration.Value<Double>) -> Power.Value<Double> {
        let s = time.underlying - ignition
        guard s > 0 else { return .zero }
        let peak = heat.peak.underlying
        let steady = heat.steady.underlying
        let onset = 1 - Double.math.exp(-s / rise.underlying)
        return Power.watts((steady + (peak - steady) * Double.math.exp(-s / fall.underlying)) * onset)
    }

    /// The flare: the flame's heat release and its gas's speed, `flow` × (Q̇ / Q̇_peak)^(1/3).
    func flare(
        count: Int,
        interval: Time.Duration.Value<Double>,
        distance: Space::Space.Length<Space.Physical, Double>,
        seed: UInt64
    ) -> [Double] {
        let dt = interval.underlying
        let heats = (0..<count).map { release(at: Time.Duration.seconds(Double($0) * dt)) }
        let peak = heat.peak.underlying
        let speeds = heats.map { q in
            Velocity.amount(flow.underlying * Double.math.pow(Swift.max(q.underlying, 0) / peak, 1.0 / 3))
        }
        return flame.pressures(
            heat: heats,
            speeds: speeds,
            interval: interval,
            air: air,
            distance: distance,
            seed: seed
        ).map { $0.underlying }
    }
}
