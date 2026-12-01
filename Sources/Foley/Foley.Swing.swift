internal import Numeric
internal import Threefry

extension Foley {
    /// Something swung through still air: a stick, a branch or a cloth's hem, as the cylinders it is made of, each
    /// shedding its aeolian tone at the speed the swing has reached.
    ///
    /// The air is still and the body moves, which sheds as the wind past a body at rest does. Its speed rises and
    /// falls over `duration` as `peak` × sin(π t / duration)^`shape`.
    public struct Swing: Sendable {
        public var bodies: [Acoustics.Turbulence.Body]
        public var peak: Velocity.Value<Double>
        public var duration: Time.Duration.Value<Double>
        public var shape: Double
        public var air: Acoustics.Air
        /// Draws each body's starting phase.
        public var seed: UInt64

        public init(
            bodies: [Acoustics.Turbulence.Body],
            peak: Velocity.Value<Double>,
            duration: Time.Duration.Value<Double>,
            shape: Double = 2,
            air: Acoustics.Air = .room,
            seed: UInt64 = 0
        ) {
            self.bodies = bodies
            self.peak = peak
            self.duration = duration
            self.shape = shape
            self.air = air
            self.seed = seed
        }
    }
}

extension Foley.Swing {
    /// The speed `time` into the swing.
    public func speed(at time: Time.Duration.Value<Double>) -> Velocity.Value<Double> {
        let share = time.underlying / duration.underlying
        guard share > 0, share < 1 else { return .zero }
        return Velocity.amount(peak.underlying * Double.math.pow(Double.math.sin(Double.pi * share), shape))
    }

    /// The sound pressure at the listener, one value for each `interval` from the start of the swing to its end.
    ///
    /// As swift-acoustics-turbulence's `Wind.pressures` does for gusts: every 32 samples the speed is read at the
    /// middle of the block, and each body's tone takes that speed's shedding frequency and the amplitude
    /// √2 × `Cylinder.pressure` (Curle 1955 in Phillips's 1956 form), gliding there across the block.
    public func pressures(interval: Time.Duration.Value<Double>) -> [Pressure.Value<Double>] {
        let dt = interval.underlying
        let count = Swift.max(Int((duration.underlying / dt).rounded(.up)), 0)
        let block = 32
        var draws = Threefry.Generator(key: Threefry.Key(seed: seed), stream: 0x7377_696E_67)
        var phasors: [(re: Double, im: Double)] = bodies.indices.map { _ in
            let phase = 2 * Double.pi * draws.unit(as: Double.self)
            return (Double.math.cos(phase), Double.math.sin(phase))
        }
        var amplitudes = [Double](repeating: 0, count: bodies.count)
        var out = [Double](repeating: 0, count: count)
        var start = 0
        while start < count {
            let n = Swift.min(block, count - start)
            let speed = self.speed(at: Time.Duration.amount((Double(start) + Double(n) / 2) * dt))
            for index in bodies.indices {
                let body = bodies[index]
                let hertz = body.cylinder.shedding(speed: speed, air: air)?.underlying ?? 0
                var target = 0.0
                if hertz > 0, hertz * dt < 0.5 {
                    let rms = body.cylinder.pressure(speed: speed, air: air, distance: body.distance, alignment: body.alignment)
                    target = 2.0.squareRoot() * rms.underlying
                }
                let from = amplitudes[index]
                let step = (target - from) / Double(n)
                let turn = 2 * Double.pi * hertz * dt
                let c = Double.math.cos(turn)
                let s = Double.math.sin(turn)
                var (re, im) = phasors[index]
                var j = 0
                while j < n {
                    out[start + j] += (from + step * Double(j + 1)) * im
                    (re, im) = (re * c - im * s, re * s + im * c)
                    j += 1
                }
                let norm = (re * re + im * im).squareRoot()
                phasors[index] = (re / norm, im / norm)
                amplitudes[index] = target
            }
            start += n
        }
        return out.map { Pressure.pascals($0) }
    }
}
