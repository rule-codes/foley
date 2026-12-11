internal import Numeric

extension Foley {
    public struct Striker: Hashable, Sendable {
        public var mass: Mass.Value<Double>
        public var elastic: Contact.Elastic
        public var radius: Space::Space.Length<Space.Physical, Double>

        public init(mass: Mass.Value<Double>, elastic: Contact.Elastic, radius: Space::Space.Length<Space.Physical, Double>) {
            self.mass = mass
            self.elastic = elastic
            self.radius = radius
        }
    }
}

extension Foley.Striker {
    public static func foot(weight: Double) -> Self {
        let weight = Swift.min(Swift.max(weight, 0), 1)
        return Self(
            mass: Mass.kilograms(0.2 * Double.math.pow(50, weight)),
            elastic: Contact.Elastic(young: Modulus.Young.pascals(5e6), poisson: Strain.Ratio.amount(0.45)),
            radius: Space.Physical.metres(0.02 + 0.03 * weight)
        )
    }

    public static var frame: Self {
        let fir = Foley.Material.douglasFir
        return Self(mass: Mass.kilograms(1_000), elastic: fir.elastic, radius: Space.Physical.metres(0.01))
    }

    public static func part(
        of material: Foley.Material,
        mass: Mass.Value<Double>,
        radius: Space::Space.Length<Space.Physical, Double>
    ) -> Self {
        Self(mass: mass, elastic: material.elastic, radius: radius)
    }
}
