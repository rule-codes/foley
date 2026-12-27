#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Foley
    import Testing

    extension Allocations {
        @Test
        func `Foley.Breeze.pressures(lasting:interval:) makes its pressures`() {
            let breeze = Foley.Breeze(strength: 0.5, seed: 1)
            Self.record("Foley.Breeze.pressures(lasting:interval:)", expected: 32) {
                do throws(Foley.Error) {
                    try Benchmark.consume(breeze.pressures(lasting: Time.Duration.seconds(0.01), interval: Time.Duration.seconds(1 / 48_000.0)))
                } catch {
                    Issue.record(error)
                }
            }
        }

        @Test
        func `Foley.Match's calls`() throws {
            let box = try Foley.Body.door()
            Self.record("Foley.Match.init(box:)", expected: 0) {
                Benchmark.consume(Foley.Match(box: box))
            }
            let match = Foley.Match(box: box)
            Self.record("Foley.Match.release(at:)", expected: 0) {
                Benchmark.consume(match.release(at: Time.Duration.seconds(0.1)))
            }
            Self.record("Foley.Match.pressures(interval:distance:seed:)", expected: 17) {
                do throws(Foley.Error) {
                    try Benchmark.consume(match.pressures(interval: Time.Duration.seconds(1 / 8_000.0)))
                } catch {
                    Issue.record(error)
                }
            }
        }

        @Test
        func `Foley.Puff's calls`() {
            let puff = Foley.Puff(duration: Time.Duration.seconds(0.01))
            Self.record("Foley.Puff.speed(at:)", expected: 0) {
                Benchmark.consume(puff.speed(at: Time.Duration.seconds(0.005)))
            }
            Self.record("Foley.Puff.pressures(interval:distance:)", expected: 3) {
                do throws(Foley.Error) {
                    try Benchmark.consume(puff.pressures(interval: Time.Duration.seconds(1 / 48_000.0)))
                } catch {
                    Issue.record(error)
                }
            }
        }

        @Test
        func `Foley.Step.pressures(interval:distance:) makes its pressures`() {
            let step = Foley.Step(weight: 0.5)
            Self.record("Foley.Step.pressures(interval:distance:)", expected: 6) {
                do throws(Foley.Error) {
                    try Benchmark.consume(step.pressures(interval: Time.Duration.seconds(1 / 8_000.0)))
                } catch {
                    Issue.record(error)
                }
            }
        }

        @Test
        func `Foley.Swing's calls`() {
            let stick = Acoustics.Turbulence.Cylinder(
                diameter: Space.Physical.metres(0.006),
                span: Space.Physical.metres(0.5),
                lift: 0.5,
                correlation: Space.Physical.metres(0.03)
            )
            let bodies = [Acoustics.Turbulence.Body(cylinder: stick, distance: Space.Physical.metres(1), alignment: 1)]
            Self.record("Foley.Swing.init(bodies:peak:duration:shape:air:seed:)", expected: 0) {
                Benchmark.consume(Foley.Swing(bodies: bodies, peak: Velocity.amount(20), duration: Time.Duration.seconds(0.01)))
            }
            let swing = Foley.Swing(bodies: bodies, peak: Velocity.amount(20), duration: Time.Duration.seconds(0.01))
            Self.record("Foley.Swing.speed(at:)", expected: 0) {
                Benchmark.consume(swing.speed(at: Time.Duration.seconds(0.005)))
            }
            Self.record("Foley.Swing.pressures(interval:)", expected: 3) {
                do throws(Foley.Error) {
                    try Benchmark.consume(swing.pressures(interval: Time.Duration.seconds(1 / 48_000.0)))
                } catch {
                    Issue.record(error)
                }
            }
        }
    }
#endif
