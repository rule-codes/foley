extension Foley {
    static func samples(
        _ duration: Time.Duration.Value<Double>,
        every interval: Time.Duration.Value<Double>,
        rounded rule: FloatingPointRoundingRule = .up
    ) throws(Foley.Error) -> Int {
        let dt = interval.underlying
        guard dt > 0, let count = Int(exactly: Swift.max((duration.underlying / dt).rounded(rule), 0)),
            count >= 0
        else { throw .interval }
        return count
    }

    static func hears(_ frequency: Double, every dt: Double) -> Bool {
        frequency > 20 && frequency * dt < 0.5
    }
}
