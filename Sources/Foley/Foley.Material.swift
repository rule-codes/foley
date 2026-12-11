extension Foley {
    public struct Material: Hashable, Sendable {
        public var plate: Acoustics.Plate.Material
        public var elastic: Contact.Elastic
        public var loss: Loss.Value<Double>

        public init(plate: Acoustics.Plate.Material, elastic: Contact.Elastic, loss: Loss.Value<Double>) {
            self.plate = plate
            self.elastic = elastic
            self.loss = loss
        }
    }
}

extension Foley.Material {
    public static func metal(density: Double, young: Double, poisson: Double, loss: Double) -> Self {
        Self(
            plate: .isotropic(density: Density.amount(density), young: Modulus.Young.pascals(young), poisson: Strain.Ratio.amount(poisson)),
            elastic: Contact.Elastic(young: Modulus.Young.pascals(young), poisson: Strain.Ratio.amount(poisson)),
            loss: Loss.amount(loss)
        )
    }

    public func losing(_ loss: Loss.Value<Double>) -> Self {
        var material = self
        material.loss = loss
        return material
    }

    public func ringing(for time: Time.Duration.Value<Double>, at frequency: Frequency.Value<Double>) -> Self {
        losing(Loss.amount(1 / (Double.pi * frequency.underlying * time.underlying)))
    }

    public static var steel: Self { .metal(density: 7_850, young: 200e9, poisson: 0.29, loss: 1e-4) }

    public static var brass: Self { .metal(density: 8_530, young: 110e9, poisson: 0.35, loss: 1e-3) }

    public static var bronze: Self { .metal(density: 8_600, young: 100e9, poisson: 0.34, loss: 3e-4) }

    public static var douglasFir: Self {
        let wood = Acoustics.Plate.Material.Wood.douglasFir
        return Self(
            plate: Acoustics.Plate.Material(wood, cut: .flat),
            elastic: Contact.Elastic(young: wood.young.radial, poisson: wood.poisson.radial),
            loss: Loss.amount(0.01)
        )
    }
}

extension Foley.Material {
    public static var paperboard: Self {
        Self(
            plate: .isotropic(
                density: Density.amount(700),
                young: Modulus.Young.pascals(4e9),
                poisson: Strain.Ratio.amount(0.3)
            ),
            elastic: Contact.Elastic(young: Modulus.Young.pascals(4e9), poisson: Strain.Ratio.amount(0.3)),
            loss: Loss.amount(0.05)
        )
    }
}
