// MARK: - GADTPass

/// A single named transformation in the GADT macro expansion pipeline.
///
/// Each pass has a typed `Input` and a typed `Output`. Passes are protocol conformances so
/// unit tests can supply a mock conformer without triggering a full macro expansion. In
/// production the compiler resolves all `some GADTPass` witnesses statically; there is no
/// dynamic dispatch in the plugin's hot path.
///
/// **Design decision D1 (Phase 1):** Protocol-based over typed-closure struct. The protocol
/// gives swappability for testing while the compiler's static-dispatch path for concrete
/// conformers produces identical code to a closure approach. See the architecture spec
/// `docs/specs/2026-08-08-gadt-macro-decomposition-architecture.md` for the full rationale.
///
/// **Usage (production pipeline):**
/// ```swift
/// let pass = GADTStructShapePass()
/// let output = try pass.run(input)
/// ```
///
/// **Usage (test conformer):**
/// ```swift
/// struct TestShapePass: GADTPass {
///     typealias Input = GADTStructShapeInput
///     typealias Output = GADTStructShapeOutput
///     func run(_ input: borrowing GADTStructShapeInput) throws(GADTPassError) -> GADTStructShapeOutput { … }
/// }
/// ```
public protocol GADTPass {
    /// The typed input this pass consumes.
    ///
    /// Suppressing `Copyable` is a forward-compatibility affordance: all current pass types
    /// are copyable and satisfy `~Copyable` trivially. The suppression reserves the ability
    /// to introduce non-copyable pass inputs (e.g. move-only syntax bundles) without
    /// breaking existing conformers.
    associatedtype Input: GADTPassInput & ~Copyable
    /// The typed output this pass produces.
    ///
    /// Suppressing `Copyable` is symmetric with `Input` and serves the same forward-
    /// compatibility purpose. All current output types are copyable.
    associatedtype Output: GADTPassOutput & ~Copyable

    /// Runs the pass, transforming `input` into `Output`, or throwing a `GADTPassError`
    /// when the input does not satisfy the pass's preconditions.
    ///
    /// - Parameter input: The typed input bundle. Borrowed — the pass reads but does not
    ///   consume the input, allowing the caller to fan one input to multiple passes without
    ///   copies. Borrowing also enforces that pass inputs are value types.
    func run(_ input: borrowing Input) throws(GADTPassError) -> Output
}

// MARK: - GADTPassInput

/// A marker protocol that all pass-input types conform to.
///
/// The marker enables type-level constraints (e.g. `where P.Input: GADTPassInput`) and
/// makes the input/output taxonomy self-describing in Xcode's type hierarchy browser.
/// No requirements are added — concrete inputs add their own stored properties.
///
/// `~Copyable` is suppressed so that large syntax-tree wrappers (e.g. `DeclSyntax` bundles)
/// recommended as `~Copyable` by coding-standards §7.2 can satisfy this constraint without
/// forcing a copy. `Copyable` types continue to conform — suppression is permissive, not
/// restrictive.
public protocol GADTPassInput: ~Copyable {}

// MARK: - GADTPassOutput

/// A marker protocol that all pass-output types conform to.
///
/// Symmetric with `GADTPassInput` — enables type-level constraints and is self-documenting.
/// No requirements are added — concrete outputs add their own stored properties.
///
/// `~Copyable` is suppressed for the same reason as `GADTPassInput`: output types may be
/// large syntax-tree values that should be movable rather than copied.
public protocol GADTPassOutput: ~Copyable {}

// MARK: - GADTPassError

/// Typed error values a `GADTPass` may throw when the input does not satisfy the pass's
/// preconditions.
///
/// Each case names the pass that detected the problem (as a `String` rather than a metatype
/// reference so the error is `Sendable` without existential boxing) and carries a
/// human-readable description. The `unexpectedShape` case is a catch-all for structural
/// mismatches that do not fit the specific validation categories.
public enum GADTPassError: Error, Sendable, CustomStringConvertible {
    /// The input did not attach to the expected declaration kind (e.g. not an `enum`).
    case wrongAttachmentKind(pass: String, detail: String)
    /// A required argument was missing from the macro attribute.
    case missingArgument(pass: String, argument: String)
    /// A structural precondition of the pass was not met.
    case unexpectedShape(pass: String, detail: String)

    public var description: String {
        switch self {
            case let .wrongAttachmentKind(pass, detail):
                "[\(pass)] wrong attachment kind: \(detail)"
            case let .missingArgument(pass, argument):
                "[\(pass)] missing argument: \(argument)"
            case let .unexpectedShape(pass, detail):
                "[\(pass)] unexpected shape: \(detail)"
        }
    }
}

// MARK: - GADTPassErrors

/// An `Error`-conforming wrapper around a batch of `GADTPassError` values.
///
/// Single-error passes throw `GADTPassError` directly. Multi-error validation pipelines
/// (e.g. strict positivity checking across all cases) collect errors into a `GADTPassErrors`
/// so callers can emit all diagnostics in one pass rather than one error per re-expansion.
/// Using a wrapper type (rather than `[GADTPassError]` directly) satisfies `Result`'s
/// `Failure: Error` constraint.
public struct GADTPassErrors: Error, Sendable, CustomStringConvertible {
    /// The individual errors that were accumulated.
    public let errors: [GADTPassError]

    public init(_ errors: [GADTPassError]) {
        self.errors = errors
    }

    public var description: String {
        errors.map(\.description).joined(separator: "\n")
    }
}

// MARK: - GADTPassResult

/// A `Result` alias for passes that accumulate multiple errors before failing.
///
/// Single-error passes throw directly; multi-error validation pipelines (e.g. strict
/// positivity checking across all cases) collect `GADTPassError` values into a `GADTPassErrors`
/// batch so callers can emit all diagnostics in one pass rather than one error per re-expansion.
public typealias GADTPassResult<Output: GADTPassOutput & ~Copyable> = Result<Output, GADTPassErrors>
