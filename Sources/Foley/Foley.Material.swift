extension Foley {
    /// What a struck body is made of: how it bends, how it gives where it is touched, and how much of each cycle
    /// it loses inside.
    public struct Material: Hashable, Sendable {
        /// The material as a plate bends it, its first axis along the body's length.
        public var plate: Acoustics.Plate.Material
        /// The material as a contact presses into it.
        public var elastic: Contact.Elastic
        /// The loss factor η of its bending: a mode at f falls as e^(−π f η t).
        public var loss: Loss.Value<Double>

        public init(plate: Acoustics.Plate.Material, elastic: Contact.Elastic, loss: Loss.Value<Double>) {
            self.plate = plate
            self.elastic = elastic
            self.loss = loss
        }
    }
}

extension Foley.Material {
    /// An isotropic metal of this density, Young's modulus, Poisson's ratio and loss factor.
    public static func metal(density: Double, young: Double, poisson: Double, loss: Double) -> Self {
        Self(
            plate: .isotropic(density: Density.amount(density), young: Modulus.Young.pascals(young), poisson: Strain.Ratio.amount(poisson)),
            elastic: Contact.Elastic(young: Modulus.Young.pascals(young), poisson: Strain.Ratio.amount(poisson)),
            loss: Loss.amount(loss)
        )
    }

    /// This material at loss factor `loss`, as the hand or the mount that holds a body chooses it.
    public func losing(_ loss: Loss.Value<Double>) -> Self {
        var material = self
        material.loss = loss
        return material
    }

    /// This material at the loss that lets a mode at `frequency` ring for `time` to 1/e: η = 1 / (π f τ), since a
    /// mode at f falls as e^(−π f η t).
    public func ringing(for time: Time.Duration.Value<Double>, at frequency: Frequency.Value<Double>) -> Self {
        losing(Loss.amount(1 / (Double.pi * frequency.underlying * time.underlying)))
    }

    /// Carbon steel: 7850 kg/m³, E = 200 GPa, ν = 0.29 (ASM Handbook, vol. 1, carbon steels at room temperature).
    /// Loss factor 10⁻⁴, inside the 0.6 × 10⁻⁴ to 10⁻³ Cremer, Heckl and Petersson (2005, *Structure-Borne Sound*,
    /// Table 3.1) give for steel.
    public static var steel: Self { .metal(density: 7_850, young: 200e9, poisson: 0.29, loss: 1e-4) }

    /// Cartridge brass (70 Cu–30 Zn): 8530 kg/m³, E = 110 GPa, ν = 0.35 (ASM Handbook, vol. 2, C26000). Loss
    /// factor 10⁻³, the upper end Cremer, Heckl and Petersson (2005, Table 3.1) give for brass, as a coin or a
    /// small fitting is held loosely.
    public static var brass: Self { .metal(density: 8_530, young: 110e9, poisson: 0.35, loss: 1e-3) }

    /// Bell bronze (about 78 Cu–22 Sn): 8600 kg/m³, E = 100 GPa, ν = 0.34. Loss factor 3 × 10⁻⁴, a bell's partials
    /// ringing for tens of seconds (Rossing and Fletcher 2004, *Principles of Vibration and Sound*, §11). Chosen
    /// within those sources' ranges, not quoted.
    public static var bronze: Self { .metal(density: 8_600, young: 100e9, poisson: 0.34, loss: 3e-4) }

    /// Coast Douglas-fir, flatsawn, its grain along the board (swift-acoustics-plate's USDA Wood Handbook data). It
    /// is pressed across the grain, radially, as a floor or a door is touched. Loss factor 0.01, the value the
    /// lute's body uses for its wood.
    public static var douglasFir: Self {
        let wood = Acoustics.Plate.Material.Wood.douglasFir
        return Self(
            plate: Acoustics.Plate.Material(wood, cut: .flat),
            elastic: Contact.Elastic(young: wood.young.radial, poisson: wood.poisson.longitudinalRadial),
            loss: Loss.amount(0.01)
        )
    }
}

extension Foley.Material {
    /// Paperboard, as a matchbox is folded from: 700 kg/m³, E = 4 GPa, ν = 0.3, loss factor 0.05, the box held in the hand. All chosen, as
    /// typical rather than measured, and taken as isotropic: a board is stiffer along its machine direction than
    /// across it.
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
