extension Foley {
    public struct Ground: Hashable, Sendable {
        public var density: Density.Value<Double>
        public var shear: Velocity.Value<Double>
        public var poisson: Strain.Ratio.Value<Double>
        public var stone: Density.Value<Double>
        public var elastic: Contact.Elastic
        public var smallest: Space::Space.Length<Space.Physical, Double>
        public var largest: Space::Space.Length<Space.Physical, Double>
        public var fewest: Int
        public var most: Int

        public init(
            density: Density.Value<Double>,
            shear: Velocity.Value<Double>,
            poisson: Strain.Ratio.Value<Double>,
            stone: Density.Value<Double>,
            elastic: Contact.Elastic,
            smallest: Space::Space.Length<Space.Physical, Double>,
            largest: Space::Space.Length<Space.Physical, Double>,
            fewest: Cardinal,
            most: Cardinal
        ) {
            self.density = density
            self.shear = shear
            self.poisson = poisson
            self.stone = stone
            self.elastic = elastic
            self.smallest = smallest
            self.largest = largest
            self.fewest = Int(bitPattern: fewest)
            self.most = Int(bitPattern: most)
        }
    }
}

extension Foley.Ground {
    public var modulus: Modulus.Shear.Value<Double> {
        Modulus.Shear.pascals(density.underlying * shear.underlying * shear.underlying)
    }

    public var soil: Contact.Elastic {
        Contact.Elastic(
            young: Modulus.Young.pascals(2 * modulus.underlying * (1 + poisson.underlying)),
            poisson: poisson
        )
    }

    public static var road: Self {
        Self(
            density: Density.amount(1_700),
            shear: Velocity.amount(100),
            poisson: Strain.Ratio.amount(0.3),
            stone: Density.amount(2_650),
            elastic: Contact.Elastic(young: Modulus.Young.pascals(95e9), poisson: Strain.Ratio.amount(0.08)),
            smallest: Space.Physical.metres(0.000_5),
            largest: Space.Physical.metres(0.002_5),
            fewest: 6,
            most: 24
        )
    }
}
