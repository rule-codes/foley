#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Foley
    import Testing

    extension Allocations {
        @Test
        func `Foley.Ground.init(density:shear:poisson:stone:elastic:smallest:largest:fewest:most:) stores its values`() {
            let road = Foley.Ground.road
            Self.record("Foley.Ground.init(density:shear:poisson:stone:elastic:smallest:largest:fewest:most:)", expected: 0) {
                Benchmark.consume(
                    Foley.Ground(
                        density: road.density,
                        shear: road.shear,
                        poisson: road.poisson,
                        stone: road.stone,
                        elastic: road.elastic,
                        smallest: road.smallest,
                        largest: road.largest,
                        fewest: 4,
                        most: 40
                    )
                )
            }
        }

        @Test
        func `Foley.Material's calls`() {
            let steel = Foley.Material.steel
            Self.record("Foley.Material.init(plate:elastic:loss:)", expected: 0) {
                Benchmark.consume(Foley.Material(plate: steel.plate, elastic: steel.elastic, loss: steel.loss))
            }
            Self.record("Foley.Material.losing(_:)", expected: 0) {
                Benchmark.consume(steel.losing(steel.loss))
            }
            Self.record("Foley.Material.ringing(for:at:)", expected: 0) {
                Benchmark.consume(steel.ringing(for: Time.Duration.seconds(1.0), at: Frequency.hertz(440)))
            }
        }

        @Test
        func `Foley.Strike.init(duration:rings:) stores its rings`() throws {
            let rings = try Foley.Body.door().slammed().rings
            Self.record("Foley.Strike.init(duration:rings:)", expected: 0) {
                Benchmark.consume(Foley.Strike(duration: Time.Duration.seconds(0.001), rings: rings))
            }
        }

        @Test
        func `Foley.Striker's calls`() {
            let frame = Foley.Striker.frame
            Self.record("Foley.Striker.init(mass:elastic:radius:)", expected: 0) {
                Benchmark.consume(Foley.Striker(mass: frame.mass, elastic: frame.elastic, radius: frame.radius))
            }
            Self.record("Foley.Striker.part(of:mass:radius:)", expected: 0) {
                Benchmark.consume(Foley.Striker.part(of: .steel, mass: frame.mass, radius: frame.radius))
            }
        }
    }
#endif
