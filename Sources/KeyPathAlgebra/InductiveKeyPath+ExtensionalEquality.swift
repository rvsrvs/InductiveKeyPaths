//
//  InductiveKeyPath+ExtensionalEquality.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/28/26.
//

@_spi(Internals) import InductiveKeyPath

// MARK: - Extensional match (~=)

/// ~= is extensional equality: true when both paths have the same cut-eliminated
/// component sequence, regardless of structural representation or Next type.
///
/// Two overloads handle the two cases:
///
///   same-type free function (Next shared): for path1 ~= path2 (same Next type).
///     A free function is required here because Swift's overload resolution prefers
///     the stdlib's free function ~=<T:Equatable>(a:T,b:T) over a static member when
///     both operands share the same type. This same-type free function is more
///     structurally specific (constrains both sides to the same IKP<Root,Next,Value>)
///     than either the static member or the stdlib overload, so it wins.
///
///   cross-Next static member (N2 free): for path1 ~= path3 (different Next types).
///     The stdlib's ~=<T> cannot unify across different types, so only our static
///     member applies. Defined as a static member (not a free function) to avoid
///     introducing a cross-Next free function that would be ambiguous with the stdlib
///     for same-type calls.
///
/// Same Root and Value are required — different destinations are never extensionally
/// equivalent,  but there can be many overloads to cover various cases of Next,
/// all of which use strict equality of the _componentKeyPaths_, because the component
/// keypaths were put through cut elimination on construction.
public func ~= <Root, Next, Value>(
    lhs: InductiveKeyPath<Root, Next, Value>,
    rhs: InductiveKeyPath<Root, Next, Value>
) -> Bool {
    lhs.componentKeyPaths == rhs.componentKeyPaths
}

public extension InductiveKeyPath {
    static func ~=(lhs: Self, rhs: InductiveKeyPath<Root, some Any, Value>) -> Bool {
        lhs.componentKeyPaths == rhs.componentKeyPaths
    }
}

// MARK: - Extensional partial order (>=~, <=~, >~, <~)

// Extensional counterparts to the intensional >=, <=, >, < static methods.
// As free functions with both operands generic, they mirror ~= in design:
// both sides can have any Next type (cross-Next), and unlike ~= the Value
// types can differ (a superpath leads to a different destination than its subpath).
// Same Root constraint is preserved — prefix comparison across unrelated
// root types is not meaningful.
infix operator >=~: ComparisonPrecedence
infix operator <=~: ComparisonPrecedence
infix operator >~: ComparisonPrecedence
infix operator <~: ComparisonPrecedence

public func >=~ <Root>(
    lhs: InductiveKeyPath<Root, some Any, some Any>,
    rhs: InductiveKeyPath<Root, some Any, some Any>
) -> Bool {
    lhs.isSuperpath(of: rhs)
}

public func <=~ <Root>(
    lhs: InductiveKeyPath<Root, some Any, some Any>,
    rhs: InductiveKeyPath<Root, some Any, some Any>
) -> Bool {
    rhs.isSuperpath(of: lhs)
}

public func >~ <Root>(
    lhs: InductiveKeyPath<Root, some Any, some Any>,
    rhs: InductiveKeyPath<Root, some Any, some Any>
) -> Bool {
    lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs)
}

public func <~ <Root>(
    lhs: InductiveKeyPath<Root, some Any, some Any>,
    rhs: InductiveKeyPath<Root, some Any, some Any>
) -> Bool {
    rhs.isSuperpath(of: lhs) && !lhs.isSuperpath(of: rhs)
}
