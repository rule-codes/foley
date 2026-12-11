internal import Numeric
internal import Threefry

extension Foley {
    public struct Match: Sendable {
        public let box: Foley.Body
        public var head: Mass.Value<Double>
        public var slope: Double
        public var spacing: Space::Space.Length<Space.Physical, Double>
        public var speed: Velocity.Value<Double>
        public var stroke: Time.Duration.Value<Double>
        public var flame: Acoustics.Turbulence.Flame
        public var heat: (peak: Power.Value<Double>, steady: Power.Value<Double>)
        public var rise: Time.Duration.Value<Double>
        public var fall: Time.Duration.Value<Double>
        public var flow: Velocity.Value<Double>
        public var air: Acoustics.Air
    }
}

extension Foley.Match {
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

    public static var length: Time.Duration.Value<Double> { Time.Duration.seconds(0.8) }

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
    var touch: Double { 0.005 }
    var ignition: Double { touch + stroke.underlying }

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

    public func release(at time: Time.Duration.Value<Double>) -> Power.Value<Double> {
        let s = time.underlying - ignition
        guard s > 0 else { return .zero }
        let peak = heat.peak.underlying
        let steady = heat.steady.underlying
        let onset = 1 - Double.math.exp(-s / rise.underlying)
        return Power.watts((steady + (peak - steady) * Double.math.exp(-s / fall.underlying)) * onset)
    }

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
