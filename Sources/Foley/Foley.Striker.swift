internal import Numeric

extension Foley {
    /// What strikes a body: its mass, how it gives, and the radius of the part that touches.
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
    /// A foot landing: a cat's paw at a `weight` of 0 up to a donkey's hoof at 1.
    ///
    /// The mass the floor stops is 0.2 kg to 10 kg, evenly on a logarithmic scale, under a pad 20 to 50 mm in
    /// radius that gives as a soft rubber does, E = 5 MPa, ν = 0.45. All chosen: no measured effective mass of a
    /// footfall was used.
    public static func foot(weight: Double) -> Self {
        let weight = Swift.min(Swift.max(weight, 0), 1)
        return Self(
            mass: Mass.kilograms(0.2 * Double.math.pow(50, weight)),
            elastic: Contact.Elastic(young: Modulus.Young.pascals(5e6), poisson: Strain.Ratio.amount(0.45)),
            radius: Space.Physical.metres(0.02 + 0.03 * weight)
        )
    }

    /// The door's frame met by the leaf: a stop of Douglas-fir, pressed across the grain at an edge of 10 mm
    /// radius, held by a wall, so it does not move (chosen).
    public static var frame: Self {
        let fir = Foley.Material.douglasFir
        return Self(mass: Mass.kilograms(1_000), elastic: fir.elastic, radius: Space.Physical.metres(0.01))
    }

    /// A small part of `material`, of `mass`, touching with a rounded edge of `radius`: a pallet, a blade, a coin,
    /// a hammer.
    public static func part(
        of material: Foley.Material,
        mass: Mass.Value<Double>,
        radius: Space::Space.Length<Space.Physical, Double>
    ) -> Self {
        Self(mass: mass, elastic: material.elastic, radius: radius)
    }
}
