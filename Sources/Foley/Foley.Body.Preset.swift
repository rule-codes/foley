internal import Acoustics_Resonator
internal import Acoustics_Striker
internal import Numeric

extension Foley.Body {
    enum Preset {}
}

extension Foley.Body.Preset {
    static func solved(
        _ preset: Result<Foley.Body, Acoustics.Plate.Error>
    ) throws(Acoustics.Plate.Error) -> Foley.Body {
        switch preset {
        case .success(let body): return body
        case .failure(let error): throw error
        }
    }
}

extension Foley.Body.Preset {
    static let floorboard = Result { () throws(Acoustics.Plate.Error) -> Foley.Body in
        try Foley.Body(
            length: Space.Physical.metres(1.2),
            width: Space.Physical.metres(0.14),
            thickness: Space.Physical.metres(0.022),
            material: .douglasFir,
            edge: .supported,
            faces: 1,
            cells: (columns: 40, rows: 4),
            count: 48
        )
    }

    static let door = Result { () throws(Acoustics.Plate.Error) -> Foley.Body in
        try Foley.Body(
            length: Space.Physical.metres(2.0),
            width: Space.Physical.metres(0.8),
            thickness: Space.Physical.metres(0.04),
            material: .douglasFir,
            edge: .free,
            cells: (columns: 20, rows: 8),
            count: 40
        )
    }

    static let matchbox = Result { () throws(Acoustics.Plate.Error) -> Foley.Body in
        try Foley.Body(
            length: Space.Physical.metres(0.053),
            width: Space.Physical.metres(0.016),
            thickness: Space.Physical.metres(0.000_6),
            material: .paperboard,
            edge: .supported,
            cells: (columns: 30, rows: 9),
            count: 24
        )
    }
}
