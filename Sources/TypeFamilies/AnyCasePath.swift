/// A type-erased runtime case path — deprecated alias for ``CasePathAccessor``.
///
/// `AnyCasePath` has been renamed to ``CasePathAccessor``. The name change reflects
/// that this type stores embed/extract accessors for a single enum case and is part
/// of the `@Prism`-generated `AllCasePaths` compatibility layer.
///
/// ### Migration
///
/// Replace `AnyCasePath<Root, Value>` with ``CasePathAccessor``<Root, Value>`` at
/// all call sites. For higher-level prism construction and dispatch, prefer
/// ``InductiveCasePath`` with `@Prism`-generated `_{CaseName}Prism` witnesses.
@available(*, deprecated, renamed: "CasePathAccessor")
public typealias AnyCasePath<Root, Value> = CasePathAccessor<Root, Value>
