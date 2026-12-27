internal import Numeric
import Product_Macro
internal import Threefry

extension Foley {
    @Memberwise
    public struct Swing: Sendable {
        public var bodies: [Acoustics.Turbulence.Body]
        public var peak: Velocity.Value<Double>
        public var duration: Time.Duration.Value<Double>
        public var shape: Double = 2
        public var air: Acoustics.Air = .room
        public var seed: UInt64 = 0
    }
}

extension Foley.Swing {
    public func speed(at time: Time.Duration.Value<Double>) -> Velocity.Value<Double> {
        let share = time.underlying / duration.underlying
        guard share > 0, share < 1 else { return .zero }
        return Velocity.amount(peak.underlying * Double.math.pow(Double.math.sin(Double.pi * share), shape))
    }

    public func pressures(interval: Time.Duration.Value<Double>) throws(Foley.Error) -> [Pressure.Value<Double>] {
        let dt = interval.underlying
        let count = try Foley.samples(duration, every: interval)
        let block = 32
        var draws = Threefry.Generator(key: Threefry.Key(seed: seed), stream: 0x7377_696E_67)
        var voices: [(body: Acoustics.Turbulence.Body, re: Double, im: Double, amplitude: Double)] = bodies.map { body in
            let phase = 2 * Double.pi * draws.unit(as: Double.self)
            return (body, Double.math.cos(phase), Double.math.sin(phase), 0)
        }
        var out = [Double](repeating: 0, count: count)
        var start = 0
        while start >= 0, start < out.count {
            let n = Swift.min(block, out.count - start)
            let speed = self.speed(at: Time.Duration.amount((Double(start) + Double(n) / 2) * dt))
            for index in voices.indices {
                let body = voices[index].body
                let hertz = body.cylinder.shedding(speed: speed, air: air)?.underlying ?? 0
                var target = 0.0
                if hertz > 0, hertz * dt < 0.5 {
                    let rms = body.cylinder.pressure(speed: speed, air: air, distance: body.distance, alignment: body.alignment)
                    target = 2.0.squareRoot() * rms.underlying
                }
                let from = voices[index].amplitude
                let step = (target - from) / Double(n)
                let turn = 2 * Double.pi * hertz * dt
                let c = Double.math.cos(turn)
                let s = Double.math.sin(turn)
                var (re, im) = (voices[index].re, voices[index].im)
                var j = 1
                var position = start
                while position >= 0, position < out.count, j <= n {
                    out[position] += (from + step * Double(j)) * im
                    (re, im) = (re * c - im * s, re * s + im * c)
                    j &+= 1
                    position &+= 1
                }
                let norm = (re * re + im * im).squareRoot()
                voices[index].re = re / norm
                voices[index].im = im / norm
                voices[index].amplitude = target
            }
            start &+= n
        }
        return out.map { Pressure.pascals($0) }
    }
}

extension Foley.Swing: Swift.Equatable {}
extension Foley.Swing: Swift.Hashable {}
