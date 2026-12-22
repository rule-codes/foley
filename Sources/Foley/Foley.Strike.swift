extension Foley {
    public struct Strike: Sendable {
        public let duration: Time.Duration.Value<Double>
        public let rings: [Complex.Number<Double>]

        public init(duration: Time.Duration.Value<Double>, rings: [Complex.Number<Double>]) {
            self.duration = duration
            self.rings = rings
        }
    }
}

extension Foley.Strike: Swift.Equatable {}
extension Foley.Strike: Swift.Hashable {}
