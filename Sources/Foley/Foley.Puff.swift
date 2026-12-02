internal import Numeric

extension Foley {
    /// A puff of air, as a flame is blown out: a short jet from pursed lips, heard as the noise of its turbulence
    /// (`Acoustics.Turbulence.Jet`, Lighthill's law), falling in pitch and level as the breath dies.
    ///
    /// The speed rises over `rise` as sin², then falls as e^(−t / `fall`) until `duration`. The jet's noise peaks
    /// at St U / D and its pressure goes as U⁴, so as the breath slows it sinks and fades. Only the free jet is
    /// heard: the lips' edges and anything the jet blows against are left out.
    public struct Puff: Sendable {
        public var jet: Acoustics.Turbulence.Jet
        public var peak: Velocity.Value<Double>
        public var rise: Time.Duration.Value<Double>
        public var fall: Time.Duration.Value<Double>
        public var duration: Time.Duration.Value<Double>
        public var air: Acoustics.Air
        /// Draws the turbulence.
        public var seed: UInt64

        /// A puff through an opening of 8 mm at 15 m/s, rising over 30 ms and falling with a time constant of
        /// 0.1 s, 0.4 s in all (all chosen: a short, firm breath, as at a candle).
        public init(
            jet: Acoustics.Turbulence.Jet = Acoustics.Turbulence.Jet(diameter: Space.Physical.metres(0.008)),
            peak: Velocity.Value<Double> = Velocity.amount(15),
            rise: Time.Duration.Value<Double> = Time.Duration.seconds(0.03),
            fall: Time.Duration.Value<Double> = Time.Duration.seconds(0.1),
            duration: Time.Duration.Value<Double> = Time.Duration.seconds(0.4),
            air: Acoustics.Air = .room,
            seed: UInt64 = 0
        ) {
            self.jet = jet
            self.peak = peak
            self.rise = rise
            self.fall = fall
            self.duration = duration
            self.air = air
            self.seed = seed
        }
    }
}

extension Foley.Puff {
    /// The speed of the breath `time` after it starts.
    public func speed(at time: Time.Duration.Value<Double>) -> Velocity.Value<Double> {
        let t = time.underlying
        guard t > 0, t < duration.underlying else { return .zero }
        let r = rise.underlying
        if t < r {
            let s = Double.math.sin(Double.pi * t / (2 * r))
            return Velocity.amount(peak.underlying * s * s)
        }
        return Velocity.amount(peak.underlying * Double.math.exp(-(t - r) / fall.underlying))
    }

    /// The sound pressure at `distance`, one value each `interval` from the start of the breath to its end.
    public func pressures(
        interval: Time.Duration.Value<Double>,
        distance: Space::Space.Length<Space.Physical, Double> = Space.Physical.metres(1)
    ) -> [Pressure.Value<Double>] {
        let dt = interval.underlying
        let count = Swift.max(Int((duration.underlying / dt).rounded(.up)), 0)
        let speeds = (0..<count).map { speed(at: Time.Duration.seconds((Double($0) + 0.5) * dt)) }
        return jet.pressures(speeds: speeds, interval: interval, air: air, distance: distance, seed: seed)
    }
}
