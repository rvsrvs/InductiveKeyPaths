/// A zero-byte terminal element representing the end of a structural product sequence.
///
/// `StructuralNil` serves as the `Tail` type of a leaf node's `Components` sequence.
/// It conforms to `HopSequence` as a CPS base case: `isPrefixOf` always returns `true`
/// (the empty sequence is a prefix of everything) and `checkHead` always returns `false`
/// (there is no head to match).
public struct StructuralNil: Equatable, Hashable, Sendable {
    /// Creates the unique empty terminal value.
    public init() {}
}

/// A heterogeneous cons cell that builds structural product sequences inductively.
///
/// `StructuralProduct<Head, Tail>` pairs a `Head` value with a `Tail` value to form a
/// stack-allocated, heap-free nested pair. The `Components` sequence of a multi-hop path is
/// represented as nested `StructuralProduct` values terminating in `StructuralNil`:
///
/// ```swift
/// // A two-hop path A → B → C has:
/// // Components = StructuralProduct<PathHopID, StructuralProduct<PathHopID, StructuralNil>>
/// // components = StructuralProduct(hopID_AB, StructuralProduct(hopID_BC, StructuralNil()))
/// ```
///
/// When `Head == PathHopID` and `Tail: HopSequence`, `StructuralProduct` gains a conditional
/// `HopSequence` conformance that provides CPS prefix comparison without heap allocation.
public struct StructuralProduct<Head: Equatable & Hashable & Sendable, Tail: Equatable & Hashable & Sendable>: Equatable, Hashable, Sendable
{
    /// The leading element of this cons cell.
    public let head: Head
    /// The remainder of the sequence after `head`.
    public let tail: Tail

    /// Creates a cons cell with the given head and tail.
    ///
    /// - Parameters:
    ///   - head: The leading element.
    ///   - tail: The remainder of the sequence.
    public init(_ head: Head, _ tail: Tail) {
        self.head = head
        self.tail = tail
    }
}
