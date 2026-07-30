import TypeFamilies

// MARK: - NonCopyableCasePathAccessing

/// The observable operations of the **non-copyable** inductive case-path family — the `~Copyable`
/// sibling of the shipping `CasePathOperations` (Plan 3.7 Phase 2).
///
/// This is the `operations:` protocol the generated ``NonCopyableInductiveCasePath/Induction`` refines.
/// It is `~Copyable & ~Escapable` (Plan 3.1 D2): a `.borrowed`-generated `Induction` is `~Copyable`
/// and may only refine a marker that is itself `~Copyable`. The shipping `CasePathOperations` cannot be
/// reused here because it refines `Sendable, Hashable, Equatable`, all of which pin their conformers to
/// `Copyable` (Plan 3.7 D5); this fresh marker is the single concrete cost of the witness-mode route.
///
/// It declares `componentKeyPaths` plus the optic's `preview`/`review` pair as `borrowing` members so a
/// `~Copyable` `Branch` can read them off its `tail` without copying the chain (the `preview`/`review`
/// requirements are what make the branch's recursive descent into `tail` type-check); the borrowed read
/// witness comes from the `.borrowed` generation itself.
public protocol NonCopyableCasePathAccessing<Root, Value>: ~Copyable & ~Escapable {
    associatedtype Root
    associatedtype Value

    #if !EMBEDDED_SWIFT
        /// Property names in root-to-value order; identity hops (`\.self`) are cut-eliminated.
        var componentKeyPaths: [String] {
            borrowing get
        }
    #endif

    /// Attempts to extract a `Value` from `root` along this case path (the optic's `preview`).
    borrowing func preview(_ root: Root) -> Value?

    /// Embeds a `Value` back into a `Root` along this case path (the optic's `review`).
    borrowing func review(_ value: Value) -> Root
}

// MARK: - NonCopyableInductiveCasePath namespace

/// Caseless namespace enum for the **non-copyable** prism sibling family (Plan 3.7 D1).
///
/// The additive `~Copyable` counterpart to the shipping `InductiveCasePath`: the shipping `Copyable`
/// family is untouched (it keeps its value-algebra — `~=`, `Hashable`, `Set`/`Dictionary` storage),
/// while a caller who wants a long inductive case-path chain that is never copied wholesale reaches
/// this sibling by naming ``NonCopyableInductiveCasePath/Leaf``/``NonCopyableInductiveCasePath/Branch``
/// directly (the `#inductive` macros cannot produce it — their `any …Element` existential return type
/// requires `Copyable`, Plan 3.7 D5).
///
/// `@GADT(witness: .borrowed)` over the same `Signature` field shape as the shipping family emits the
/// `~Copyable` `Leaf`/`Branch`/`Induction`/`Visitor`/`Match` scaffolding plus the
/// `~Copyable & ~Escapable` borrowed read witness; the domain `componentKeyPaths`/`preview`/`review`
/// operations are supplied by the extensions below, exactly as the shipping family completes its own.
public enum NonCopyableInductiveCasePath {
    /// The ADT spec — a bare case list mirroring the shipping `InductiveCasePath.Signature`. `leaf` is a
    /// single enum-case projection from `Root` to `Value`; `branch` is a first case-hop from `Root` to
    /// an intermediate `Next`, followed by the recursive tail (``TypeFamilies/Inductive``, which `@GADT`
    /// lifts to a constrained generic tail with `Value == Tail.Value`).
    @GADT(
        namespace: NonCopyableInductiveCasePath.self,
        operations: NonCopyableCasePathAccessing.self,
        witness: .borrowed
    )
    public enum Signature<Root, Next, Value> {
        case leaf(casePath: CasePath<Root, Value>, name: StaticString)
        case branch(casePath: CasePath<Root, Next>, name: StaticString, tail: Inductive<Next, Value>)
    }
}

// MARK: - Leaf domain operations

//
// `@GADT(witness: .borrowed)` generates the `~Copyable` `Leaf`/`Branch` structs (fields, memberwise
// init, `match`/`fold`/`accept`, and the borrowed-witness primitive) and declares their conformance to
// `Induction` — which refines `NonCopyableCasePathAccessing`. The domain operations that complete that
// conformance are supplied here, in the same module, exactly as the shipping family does in
// `InductiveCasePath+Conformances.swift`. No `Hashable`/`Equatable`/`Sendable` witnesses are added: a
// `~Copyable` type cannot satisfy them (Plan 3.7 Non-Goal). The Kleisli(Maybe) partiality semantics of
// `preview`/`review` are identical to the shipping prism.
//

public extension NonCopyableInductiveCasePath.Leaf {
    #if !EMBEDDED_SWIFT
        /// The leaf's own component name, cut-eliminating an identity (`\.self`) hop.
        var componentKeyPaths: [String] {
            name == "self" ? [] : [name.nameString]
        }
    #endif

    /// Attempts to extract a `Value` from `root` along this case path (the optic's `preview`), without
    /// copying the chain (a `borrowing` read).
    borrowing func preview(_ root: Root) -> Value? {
        Case<Value>(casePath)._extract(from: root)
    }

    /// Embeds a `Value` back into a `Root` along this case path (the optic's `review`), without copying
    /// the chain (a `borrowing` read).
    borrowing func review(_ value: Value) -> Root {
        // swiftlint:disable:next force_cast
        Case<Value>(casePath)._embed(value) as! Root
    }
}

// MARK: - Branch domain operations

/// The `Tail` generic parameter defaults back to `Copyable` in an extension unless the suppression is
/// restated (SE-0390); `where Tail: ~Copyable` admits the constrained non-copyable tail.
public extension NonCopyableInductiveCasePath.Branch where Tail: ~Copyable {
    #if !EMBEDDED_SWIFT
        /// This branch's own component name (identity-eliminated) followed by the tail's components.
        var componentKeyPaths: [String] {
            (name == "self" ? [] : [name.nameString]) + tail.componentKeyPaths
        }
    #endif

    /// Attempts to extract a `Value` from `root` by hopping into `Next` and previewing the tail (the
    /// optic's `preview`), without copying the chain (a `borrowing` read).
    borrowing func preview(_ root: Root) -> Value? {
        guard let next = Case<Next>(casePath)._extract(from: root) else { return nil }
        return tail.preview(next)
    }

    /// Embeds a `Value` back into a `Root` by reviewing the tail then embedding into `Next` (the optic's
    /// `review`), without copying the chain (a `borrowing` read).
    borrowing func review(_ value: Value) -> Root {
        let next = tail.review(value)
        // swiftlint:disable:next force_cast
        return Case<Next>(casePath)._embed(next) as! Root
    }
}

// MARK: - NonCopyableInductivePath conformance

//
// The prism variant conforms to the shared borrowing-comparison bound (Plan 3.7 Phase 1): both case
// structs already expose `componentKeyPaths` through a borrowing getter, so the conformance adds no
// stored state. This is the common bound Phase 4's heterogeneous borrowing `~=` quantifies over, shared
// with the read-only variant (Phase 1) and the writable variant (Phase 3).
//

extension NonCopyableInductiveCasePath.Leaf: NonCopyableInductivePath {}

extension NonCopyableInductiveCasePath.Branch: NonCopyableInductivePath where Tail: ~Copyable {}
