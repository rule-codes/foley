# foley

Use this package when a scene needs the short sound of something touched, stepped on, shut or struck, computed from its material and shape instead of recorded.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/foley", branch: "main")`
- `.product(name: "Foley", package: "foley")`

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `Foley` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Foley

- `Foley` (enum)
- `Foley.Body` (struct)
- `Foley.Breeze` (struct)
- `Foley.Ground` (struct)
- `Foley.Match` (struct)
- `Foley.Material` (struct)
- `Foley.Puff` (struct)
- `Foley.Step` (struct)
- `Foley.Strike` (struct)
- `Foley.Striker` (struct)
- `Foley.Swing` (struct)
