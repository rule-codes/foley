internal import Numeric
internal import Threefry

extension Foley {
    /// A foot landing on the ground: the soil's push under it, and the grit it knocks.
    ///
    /// The foot (`Foley.Striker.foot`) presses its pad into the soil through Hertz's contact, and the soil gives
    /// as Lysmer's analog of a rigid round footing on an elastic half-space: a spring K = 4 G a / (1 − ν) and a
    /// dashpot C = 3.4 a² √(ρ G) / (1 − ν) (Lysmer and Richart 1966, J. Soil Mech. Found. Div. 92, 65–91), a the
    /// pad's radius. Gravity is left out: the step is the landing.
    ///
    /// Two things radiate from the landing, both heard 45° above the ground:
    /// - The soil under the pad, a piston in the rigid ground: p = ρ₀ a² dv/dt / (2r) (Kinsler, Frey, Coppens and
    ///   Sanders 2000, *Fundamentals of Acoustics*, §7.4, at low ka).
    /// - The foot, slowed as a rigid sphere of the pad's radius, with its image in the ground beside it (`sphere`).
    ///
    /// Grains of grit lie under the pad at heights spread evenly through the depth it sinks. As the pad reaches
    /// each one it drives it at its own speed into the grains below, which stop it through Hertz's contact of two
    /// equal spheres. Each is heard as a sphere whose speed changes (`sphere`). Its contact with the soft pad is
    /// slow and left out.
    public struct Step: Sendable {
        public var foot: Foley.Striker
        /// The speed of the foot as it lands.
        public var speed: Velocity.Value<Double>
        public var ground: Foley.Ground
        /// From 0, the lightest foot, to 1, the heaviest: how many grains it knocks.
        public var weight: Double
        public var air: Acoustics.Air
        /// Draws the grains: their sizes, their heights under the pad and the ways they are knocked.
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

        /// A footfall of `weight`, from a cat's paw at 0 to a donkey's hoof at 1 (`Foley.Striker.foot`), landing at
        /// 0.5 m/s (chosen, as the floorboard's tread).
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
    /// How long a step sounds: 0.25 s from the first touch.
    public static var length: Time.Duration.Value<Double> { Time.Duration.seconds(0.25) }

    /// The sound pressure at `distance`, one value each `interval` for `Foley.Step.length`, the foot touching
    /// the ground 5 ms in.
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

    /// The sound of a rigid sphere of `radius` whose speed changes, `cosine` from the line of its motion, at
    /// `distance`: ρ₀ a³ cos θ / (2r) × (dU/dt / r + d²U/dt² / c) (Koss and Alfredson 1973, J. Sound Vib. 27,
    /// 59–75).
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
    /// The landing followed every eighth of `interval`: its pressure each interval, and the pad's depth in the
    /// soil and its speed into it at the end of each.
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

    /// Adds the grains the pad knocks: each lies at a height drawn evenly through the deepest the pad sinks, and
    /// is knocked when the pad reaches it, at the pad's speed then.
    ///
    /// A grain of radius b and mass m driven at u into a grain like it is stopped by Hertz's contact of two
    /// spheres of radius b, reduced radius b/2 and reduced mass m/2, in 2.94 δ*/u, δ* = (15 (m/2) u² / (16 E*
    /// √(b/2)))^(2/5) (Johnson 1985, *Contact Mechanics*, §11.1). Its acceleration is a half-sine over that time,
    /// widened to two intervals where it is shorter, and each interval holds its mean, so nothing above half the
    /// sampling rate folds back.
    func knock(into out: inout [Double], depths: [Double], speeds: [Double], interval dt: Double, distance r: Double) {
        let deepest = depths.max() ?? 0
        guard deepest > 0 else { return }
        let count = ground.fewest + Int((Double(ground.most - ground.fewest) * weight).rounded())
        var draws = Threefry.Generator(key: Threefry.Key(seed: seed), stream: 0x6772_6974)
        let ratio = ground.largest.underlying / ground.smallest.underlying
        let modulus = ground.elastic.contact(with: ground.elastic).underlying
        var grain = 0
        while grain < count {
            let b = ground.smallest.underlying * Double.math.pow(ratio, draws.unit(as: Double.self))
            let height = deepest * draws.unit(as: Double.self)
            let cosine = 2 * draws.unit(as: Double.self) - 1
            grain += 1
            guard let reached = depths.firstIndex(where: { $0 >= height }) else { continue }
            let u = speeds[reached]
            guard u > 0 else { continue }
            let mass = ground.stone.underlying * 4 / 3 * Double.pi * b * b * b
            let squeeze = Double.math.pow(15 * (mass / 2) * u * u / (16 * modulus * (b / 2).squareRoot()), 0.4)
            let tau = Swift.max(2.94 * squeeze / u, 2 * dt)
            let before = reached > 0 ? depths[reached - 1] : 0
            let share = depths[reached] > before ? (height - before) / (depths[reached] - before) : 1
            let start = (Double(reached) + Swift.min(Swift.max(share, 0), 1)) * dt
            /// U(t) = −u (1 − cos(π t / τ)) / 2 and U′(t) = −(π u / 2τ) sin(π t / τ) over the knock.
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
