extension Foley {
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
    public func pressures(lasting duration: Time.Duration.Value<Double>, interval: Time.Duration.Value<Double>) throws(Foley.Error) -> [Pressure.Value<Double>] {
        let count = try Foley.samples(duration, every: interval, rounded: .down)
        let heard = wind.pressures(count: Cardinal(UInt(bitPattern: count)), interval: interval)
        return heard.enumerated().map { index, value in
            let edge = Swift.min(Double(index), Double(count) - Double(index)) * interval.underlying
            return Pressure.pascals(value.underlying * Swift.min(edge, 1))
        }
    }
}

extension Foley.Breeze: Swift.Equatable {}
extension Foley.Breeze: Swift.Hashable {}
