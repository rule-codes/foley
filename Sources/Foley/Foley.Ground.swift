extension Foley {
    /// The ground a foot lands on: the soil that gives under it, and the grit lying on it.
    ///
    /// The soil is an elastic half-space of this density, shear-wave speed and Poisson's ratio. The grit is
    /// grains of one stone, their radii spread evenly in log between `smallest` and `largest`.
    public struct Ground: Hashable, Sendable {
        public var density: Density.Value<Double>
        /// The speed of shear waves in the soil near its surface, which with the density gives its shear modulus
        /// G = ρ v².
        public var shear: Velocity.Value<Double>
        public var poisson: Strain.Ratio.Value<Double>
        /// The density of the grit's stone.
        public var stone: Density.Value<Double>
        /// How the grit's stone gives where two grains touch.
        public var elastic: Contact.Elastic
        public var smallest: Space::Space.Length<Space.Physical, Double>
        public var largest: Space::Space.Length<Space.Physical, Double>
        /// How many grains the lightest foot knocks.
        public var fewest: Int
        /// How many grains the heaviest foot knocks.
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
    /// The soil's shear modulus, G = ρ v².
    public var modulus: Modulus.Shear.Value<Double> {
        Modulus.Shear.pascals(density.underlying * shear.underlying * shear.underlying)
    }

    /// The soil as a contact presses into it: Young's modulus 2G (1 + ν).
    public var soil: Contact.Elastic {
        Contact.Elastic(
            young: Modulus.Young.pascals(2 * modulus.underlying * (1 + poisson.underlying)),
            poisson: poisson
        )
    }

    /// An earth road, dry and trodden, with a scatter of grit on it.
    ///
    /// All chosen, as typical rather than measured: soil of 1700 kg/m³ with shear waves at 100 m/s near the surface
    /// and ν = 0.3; quartz grit, 2650 kg/m³, E = 95 GPa, ν = 0.08, from 0.5 to 2.5 mm in radius; 6 grains knocked
    /// under the lightest foot and 24 under the heaviest.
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
