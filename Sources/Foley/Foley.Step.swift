internal import Numeric
internal import Threefry

extension Foley {
    public struct Step: Sendable {
        public var foot: Foley.Striker
        public var speed: Velocity.Value<Double>
        public var ground: Foley.Ground
        public var weight: Double
        public var air: Acoustics.Air
        public var seed: UInt64

        public init(
            foot: Foley.Striker,
            weight: Double,
            speed: Velocity.Value<Double> = Velocity.amount(0.5),
            ground: Foley.Ground = .road,
            air: Acoustics.Air = .room,
            seed: UInt64 = 0
        ) {
            self.foot = foot
            self.weight = Swift.min(Swift.max(weight, 0), 1)
            self.speed = speed
            self.ground = ground
            self.air = air
            self.seed = seed
        }

        public init(
            weight: Double,
            speed: Velocity.Value<Double> = Velocity.amount(0.5),
            ground: Foley.Ground = .road,
            seed: UInt64 = 0
        ) {
            self.init(foot: .foot(weight: weight), weight: weight, speed: speed, ground: ground, seed: seed)
        }
    }
}

extension Foley.Step {
    public static var length: Time.Duration.Value<Double> { Time.Duration.seconds(0.25) }

    public func pressures(
        interval: Time.Duration.Value<Double>,
        distance: Space::Space.Length<Space.Physical, Double> = Space.Physical.metres(1)
    ) -> [Pressure.Value<Double>] {
        let dt = interval.underlying
        let count = Int((Self.length.underlying / dt).rounded(.up))
        let landing = landing(count: count, interval: dt, distance: distance.underlying)
        var out = landing.pressures
        knock(into: &out, depths: landing.depths, speeds: landing.speeds, interval: dt, distance: distance.underlying)
        return out.map { Pressure.pascals($0) }
    }

    static func sphere(
        radius: Double,
        cosine: Double,
        distance: Double,
        air: Acoustics.Air,
        acceleration: Double,
        jerk: Double
    ) -> Double {
        let a = radius
        return air.density.underlying * a * a * a * cosine / (2 * distance)
            * (acceleration / distance + jerk / air.speed.underlying)
    }
}

extension Foley.Step {
    func landing(
        count: Int,
        interval dt: Double,
        distance r: Double
    ) -> (pressures: [Double], depths: [Double], speeds: [Double]) {
        let mass = foot.mass.underlying
        let a = foot.radius.underlying
        let g = ground.modulus.underlying
        let nu = ground.poisson.underlying
        let stiffness = 4 * g * a / (1 - nu)
        let damping = 3.4 * a * a * (ground.density.underlying * g).squareRoot() / (1 - nu)
        let contact = Contact.hertz(radius: foot.radius, between: foot.elastic, and: ground.soil)
        let lead = 0.005
        let steps = 8
        let h = dt / Double(steps)
        let above = 1 / 2.0.squareRoot()
        var footAt = -speed.underlying * lead
        var footSpeed = speed.underlying
        var soilAt = 0.0
        var soilSpeed = 0.0
        var footAcceleration = 0.0
        var pressures = [Double](repeating: 0, count: count)
        var depths = [Double](repeating: 0, count: count)
        var speeds = [Double](repeating: 0, count: count)
        var index = 0
        while index < count {
            let soilBefore = soilSpeed
            let footBefore = footAcceleration
            var step = 0
            while step < steps {
                let pressed = Swift.max(footAt - soilAt, 0)
                let force = pressed > 0 ? contact.force(pressed: Space.Physical.metres(pressed)).underlying : 0
                footAcceleration = -force / mass
                footSpeed += footAcceleration * h
                footAt += footSpeed * h
                let next = (soilAt + h * force / damping) / (1 + h * stiffness / damping)
                soilSpeed = (next - soilAt) / h
                soilAt = next
                step += 1
            }
            let piston = air.density.underlying * a * a * (soilSpeed - soilBefore) / dt / (2 * r)
            let body = Self.sphere(
                radius: a,
                cosine: above,
                distance: r,
                air: air,
                acceleration: (footAcceleration + footBefore) / 2,
                jerk: (footAcceleration - footBefore) / dt
            )
            pressures[index] = piston + 2 * body
            depths[index] = Swift.max(footAt - soilAt, 0)
            speeds[index] = Swift.max(footSpeed - soilSpeed, 0)
            index += 1
        }
        return (pressures, depths, speeds)
    }

    static func first(of reach: [Double], minimum height: Double) -> Int? {
        var low = 0
        var high = reach.count
        while low < high {
            let middle = (low + high) / 2
            if reach[middle] >= height { high = middle } else { low = middle + 1 }
        }
        return low < reach.count ? low : nil
    }

    func knock(into out: inout [Double], depths: [Double], speeds: [Double], interval dt: Double, distance r: Double) {
        let deepest = depths.reduce(0, Swift.max)
        guard deepest > 0 else { return }
        let count = ground.fewest + Int((Double(ground.most - ground.fewest) * weight).rounded())
        var draws = Threefry.Generator(key: Threefry.Key(seed: seed), stream: 0x6772_6974)
        let ratio = ground.largest.underlying / ground.smallest.underlying
        let modulus = ground.elastic.contact(with: ground.elastic).underlying
        var deepestSoFar = 0.0
        let reach = depths.map { depth -> Double in
            deepestSoFar = Swift.max(deepestSoFar, depth)
            return deepestSoFar
        }
        var grain = 0
        while grain < count {
            let b = ground.smallest.underlying * Double.math.pow(ratio, draws.unit(as: Double.self))
            let height = deepest * draws.unit(as: Double.self)
            let cosine = 2 * draws.unit(as: Double.self) - 1
            grain += 1
            guard let reached = Self.first(of: reach, minimum: height) else { continue }
            let u = speeds[reached]
            guard u > 0 else { continue }
            let mass = ground.stone.underlying * 4 / 3 * Double.pi * b * b * b
            let squeeze = Double.math.pow(15 * (mass / 2) * u * u / (16 * modulus * (b / 2).squareRoot()), 0.4)
            let tau = Swift.max(2.94 * squeeze / u, 2 * dt)
            let before = reached > 0 ? depths[reached - 1] : 0
            let share = depths[reached] > before ? (height - before) / (depths[reached] - before) : 1
            let start = (Double(reached) + Swift.min(Swift.max(share, 0), 1)) * dt
            func speed(_ t: Double) -> Double {
                t <= 0 ? 0 : t >= tau ? -u : -u * (1 - Double.math.cos(Double.pi * t / tau)) / 2
            }
            func acceleration(_ t: Double) -> Double {
                t <= 0 || t >= tau ? 0 : -Double.pi * u / (2 * tau) * Double.math.sin(Double.pi * t / tau)
            }
            var index = Int(start / dt)
            let last = Swift.min(out.count, index + Int((tau / dt).rounded(.up)) + 2)
            while index < last {
                let t0 = Double(index) * dt - start
                let t1 = t0 + dt
                out[index] += Self.sphere(
                    radius: b,
                    cosine: cosine,
                    distance: r,
                    air: air,
                    acceleration: (speed(t1) - speed(t0)) / dt,
                    jerk: (acceleration(t1) - acceleration(t0)) / dt
                )
                index += 1
            }
        }
    }
}

extension Foley.Step: Swift.Equatable {}
extension Foley.Step: Swift.Hashable {}
