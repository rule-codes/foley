#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Foley
    import Testing

    extension Allocations {
        @Test
        func `Foley.Breeze.init(strength:seed:) keeps its thicket`() {
            Self.record("Foley.Breeze.init(strength:seed:)", expected: 1) {
                Benchmark.consume(Foley.Breeze(strength: 0.5, seed: 1))
            }
        }
    }
#endif
