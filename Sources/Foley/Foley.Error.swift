extension Foley {
    public enum Error: Swift.Error, Hashable, Sendable {
        case plate(Acoustics.Plate.Error)
        case aspect
        case count
        case grains
        case interval
        case place
        case rings
        case spacing
        case time
    }
}
