extension Foley {
    /// One strike followed through its contact: how long the striker pressed, and how each of the body's modes
    /// was left ringing, as the speed V e^(iϕ) of its largest deflection, Re(V e^(iϕ) e^(iωt)) from first touch.
    public struct Strike: Sendable {
        public let duration: Time.Duration.Value<Double>
        public let rings: [Complex.Number<Double>]

        public init(duration: Time.Duration.Value<Double>, rings: [Complex.Number<Double>]) {
            self.duration = duration
            self.rings = rings
        }
    }
}
