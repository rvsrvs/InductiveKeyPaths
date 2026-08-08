import TypeFamilies

// MARK: - NonCopyableInductivePath

/// The shared marker bound the three non-copyable optic siblings all conform to (Plan 3.7 D2).
///
/// A `~Copyable` optic cannot be `Hashable`/`Equatable` or stored in a `Set`/`Dictionary`. This
/// protocol is `~Copyable & ~Escapable` so a `~Copyable` conformer is admitted; suppressing the two
/// abilities *permits* the non-copyable siblings without forbidding a `Copyable & Escapable`
/// conformer. It is an additional refinement — the per-family ``BorrowedWitnessProviding`` base is
/// unchanged and this protocol does **not** re-enter the Copyable erased-carrier walk.
///
/// Phase 3: `componentKeyPaths`-based borrowing algebra removed (the `[String]` normal form depended
/// on `name: StaticString`, which is deleted in this phase). Phase 4 will re-add borrowing
/// comparison via `HopSequence.isPrefixOf` once the non-copyable operation protocols gain
/// `Components: HopSequence`.
public protocol NonCopyableInductivePath: ~Copyable & ~Escapable {}
