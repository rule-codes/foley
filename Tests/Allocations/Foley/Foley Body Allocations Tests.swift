#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Foley
    import Testing

    extension Allocations {
        @Test
        func `Foley.Body.init solves its modes`() {
            Self.record("Foley.Body.init(length:width:thickness:material:edge:faces:cells:count:air:)", expected: 3855) {
                do throws(Acoustics.Plate.Error) {
                    let body = try Foley.Body(
                        length: Space.Physical.metres(0.3),
                        width: Space.Physical.metres(0.05),
                        thickness: Space.Physical.metres(0.005),
                        material: .steel,
                        edge: .free,
                        cells: (columns: 6, rows: 2),
                        count: 4
                    )
                    Benchmark.consume(body)
                } catch {
                    Issue.record(error)
                }
            }
        }

        @Test
        func `Foley.Body.bar(of:length:aspect:ringing:count:) solves its modes twice`() {
            Self.record("Foley.Body.bar(of:length:aspect:ringing:count:)", expected: 43722) {
                do throws(Foley.Error) {
                    let bar = try Foley.Body.bar(
                        of: .steel,
                        length: Space.Physical.metres(0.3),
                        ringing: Frequency.hertz(440),
                        count: 4
                    )
                    Benchmark.consume(bar)
                } catch {
                    Issue.record(error)
                }
            }
        }

        @Test
        func `Foley.Body's measures`() throws {
            let door = try Foley.Body.door()
            let mode = try #require(door.modes.last)
            Self.record("Foley.Body.vertex(along:across:)", expected: 0) {
                do throws(Foley.Error) {
                    try Benchmark.consume(door.vertex(along: 0.5, across: 0.5))
                } catch {
                    Issue.record(error)
                }
            }
            Self.record("Foley.Body.mass", expected: 0) {
                Benchmark.consume(door.mass)
            }
            Self.record("Foley.Body.radiation(_:)", expected: 0) {
                Benchmark.consume(door.radiation(mode))
            }
            Self.record("Foley.Body.gain(_:at:)", expected: 0) {
                Benchmark.consume(door.gain(mode, at: Space.Physical.metres(1)))
            }
            Self.record("Foley.Body.bending", expected: 7) {
                Benchmark.consume(door.bending)
            }
        }

        @Test
        func `Foley.Body's strikes`() throws {
            let door = try Foley.Body.door()
            let middle = try door.vertex(along: 0.5, across: 0.5)
            Self.record("Foley.Body.struck(at:by:speed:)", expected: 2324) {
                Benchmark.consume(door.struck(at: middle, by: .frame, speed: Velocity.amount(1)))
            }
            Self.record("Foley.Body.slammed()", expected: 1384) {
                Benchmark.consume(door.slammed())
            }
            Self.record("Foley.Body.trodden(weight:)", expected: 1488) {
                Benchmark.consume(door.trodden(weight: 0.5))
            }
        }

        @Test
        func `Foley.Body's pressures`() throws {
            let door = try Foley.Body.door()
            let strike = door.slammed()
            let strikes = [(time: Time.Duration.seconds(0.0), strike: strike)]
            Self.record("Foley.Body.pressures(_:count:interval:distance:)", expected: 2) {
                do throws(Foley.Error) {
                    try Benchmark.consume(door.pressures(strikes, count: 480, interval: Time.Duration.seconds(1 / 48_000.0)))
                } catch {
                    Issue.record(error)
                }
            }
            Self.record("Foley.Body.pressures(_:after:lasting:interval:)", expected: 3) {
                do throws(Foley.Error) {
                    Benchmark.consume(
                        try door.pressures(strike, lasting: Time.Duration.seconds(0.01), interval: Time.Duration.seconds(1 / 48_000.0))
                    )
                } catch {
                    Issue.record(error)
                }
            }
        }
    }
#endif
