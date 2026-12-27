internal import Numeric
import Product_Macro

extension Foley {
    @Memberwise
    public struct Puff: Sendable {
        public var jet: Acoustics.Turbulence.Jet = Acoustics.Turbulence.Jet(diameter: Space.Physical.metres(0.008))
        public var peak: Velocity.Value<Double> = Velocity.amount(15)
        public var rise: Time.Duration.Value<Double> = Time.Duration.seconds(0.03)
        public var fall: Time.Duration.Value<Double> = Time.Duration.seconds(0.1)
        public var duration: Time.Duration.Value<Double> = Time.Duration.seconds(0.4)
        public var air: Acoustics.Air = .room
        public var seed: UInt64 = 0
    }
}

extension Foley.Puff {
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

    public func pressures(
        interval: Time.Duration.Value<Double>,
        distance: Space::Space.Length<Space.Physical, Double> = Space.Physical.metres(1)
    ) throws(Foley.Error) -> [Pressure.Value<Double>] {
        let dt = interval.underlying
        let count = try Foley.samples(duration, every: interval)
        let speeds = (0..<count).map { speed(at: Time.Duration.seconds((Double($0) + 0.5) * dt)) }
        return jet.pressures(speeds: speeds, interval: interval, air: air, distance: distance, seed: seed)
    }
}

extension Foley.Puff: Swift.Equatable {}
extension Foley.Puff: Swift.Hashable {}
