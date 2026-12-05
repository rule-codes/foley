extension Foley {
    /// A breeze in bare twigs some metres off, rising and dying away over a second at its ends.
    ///
    /// Chosen: a mean speed of 4 m/s, 12 at a strength of 1, gusting by a quarter of it over 30 m; 300 twigs of 2 to
    /// 20 mm and 0.3 m, 5 to 30 m away. The sound is swift-acoustics-turbulence's `Wind`.
    public struct Breeze: Sendable {
        public var wind: Acoustics.Turbulence.Wind

        public init(strength: Double, seed: UInt64 = 0) {
            let speed = 4 + 8 * strength
            self.wind = Acoustics.Turbulence.Wind(
                gust: .init(mean: Velocity.amount(speed), deviation: Velocity.amount(0.25 * speed), scale: Space.Physical.metres(30)),
                bodies: Acoustics.Turbulence.Body.thicket(
                    count: 300,
                    thinnest: Space.Physical.metres(0.002),
                    thickest: Space.Physical.metres(0.02),
                    span: Space.Physical.metres(0.3),
                    lift: 0.5,
                    correlation: 3,
                    nearest: Space.Physical.metres(5),
                    farthest: Space.Physical.metres(30),
                    seed: seed
                ),
                seed: seed
            )
        }
    }
}

extension Foley.Breeze {
    /// The sound pressure over `duration`, one value each `interval`.
    public func pressures(lasting duration: Time.Duration.Value<Double>, interval: Time.Duration.Value<Double>) -> [Pressure.Value<Double>] {
        let heard = wind.pressures(count: Cardinal(UInt(Int(duration.underlying / interval.underlying))), interval: interval)
        return heard.enumerated().map { index, value in
            let edge = Double(Swift.min(index, heard.count - index)) * interval.underlying
            return Pressure.pascals(value.underlying * Swift.min(edge, 1))
        }
    }
}
