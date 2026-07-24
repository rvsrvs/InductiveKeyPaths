import Foundation
import InductiveKeyPath

// MARK: - @GADT Constraints

//
// Two Swift restrictions shape how @GADT can be used in real code:
//
// 1. @attached(peer, names: arbitrary) macros cannot introduce names at global
//    scope. The decorated enum must be nested inside a type. Examples below use
//    a caseless namespace enum as the container — the generated structs become
//    members of that namespace.
//
// 2. Swift 6 does not allow `some P` in enum case associated-value positions
//    (only properties, subscripts, and functions). The @GADT macro can parse
//    `some P` via SwiftSyntax and would generate a generic constraint, but the
//    enum declaration itself won't compile. Use `any P` for existential
//    associated values instead — the generated struct stores the existential.
//
// 3. The namespace enum itself also declares the protocol conformance (it is
//    part of the inheritance clause that @GADT reads). You must add a stub
//    implementation on the enum so the compiler is satisfied. The struct
//    extensions provide the real implementations.
//
// This target omits -warnings-as-errors so @GADT's #warning stubs appear as
// warnings rather than build errors, making the macro's behaviour observable.

// MARK: - Example 1: Concrete-type shape discriminant

//
// @GADT generates one peer struct per case, PascalCase-named.
// Named associated-value parameters become stored `let` properties.
// A zero-payload case generates a struct with no stored properties.
//
// Generated (struct body abbreviated):
//   struct Circle: ShapeKind { let radius: Double;         #warning("Implement ShapeKind conformance on Circle") }
//   struct Rect:   ShapeKind { let width, height: Double;  #warning("Implement ShapeKind conformance on Rect") }
//   struct Point:  ShapeKind {                             #warning("Implement ShapeKind conformance on Point") }
//   extension ShapeData {
//       @available(*, deprecated, ...) static func circle(...) -> Never { ... }
//       ...
//   }
//

protocol ShapeKind: Sendable {
    var area: Double { get }
    var summary: String { get }
}

enum ShapeExample {
    @GADT
    enum ShapeData: ShapeKind {
        case circle(radius: Double)
        case rect(width: Double, height: Double)
        case point
    }
}

/// The namespace enum must also satisfy ShapeKind — @GADT does not implement it.
extension ShapeExample.ShapeData {
    var area: Double {
        0
    }

    var summary: String {
        "<ShapeData — use struct constructors: Circle, Rect, Point>"
    }
}

/// Implement the requirements on each generated struct.
/// The #warning inside each struct still fires — implementing the conformance
/// does NOT suppress a #warning directive; it is unconditional.
extension ShapeExample.Circle {
    var area: Double {
        .pi * radius * radius
    }

    var summary: String {
        "circle(r:\(radius))"
    }
}

extension ShapeExample.Rect {
    var area: Double {
        width * height
    }

    var summary: String {
        "rect(\(width)×\(height))"
    }
}

extension ShapeExample.Point {
    var area: Double {
        0
    }

    var summary: String {
        "point"
    }
}

// MARK: - Example 2: Existential associated values

//
// `some P` in enum case associated-value position is not valid Swift 6.
// Use `any P` instead. @GADT then generates a struct with a stored property
// of type `any P` (an existential) rather than a generic parameter.
//
// With `any ExprNode`:
//   @GADT generates:
//     struct Lit:    ExprNode { let value: Int;              #warning(...) }
//     struct Add:    ExprNode { let lhs, rhs: any ExprNode;  #warning(...) }
//     struct Negate: ExprNode { let operand: any ExprNode;   #warning(...) }
//
// There are no generic parameters on Add or Negate — because `any P` carries
// no type information for the macro to extract. This is the existential trade-off:
// heap allocation, but simpler types. For the generic/stack-allocated version,
// you would need to write the structs by hand (without @GADT).
//

protocol ExprNode: Sendable {
    func eval() -> Int
}

enum ExprExample {
    @GADT
    enum ExprData: ExprNode {
        case lit(value: Int)
        case add(lhs: any ExprNode, rhs: any ExprNode)
        case negate(operand: any ExprNode)
    }
}

extension ExprExample.ExprData {
    func eval() -> Int {
        fatalError("Use struct constructors instead of enum cases")
    }
}

extension ExprExample.Lit {
    func eval() -> Int {
        value
    }
}

extension ExprExample.Add {
    func eval() -> Int {
        lhs.eval() + rhs.eval()
    }
}

extension ExprExample.Negate {
    func eval() -> Int {
        -operand.eval()
    }
}

// MARK: - Example 3: Access modifier and extra-conformance propagation

//
// @GADT propagates:
//   • The enum's access modifier to each struct and each stored property.
//   • All entries in the inheritance clause (including @unchecked Sendable, etc.)
//     to every generated struct.
//
// @GADT generates:
//   public struct Keyword:    @unchecked Sendable, TokenElement { public let text: String; #warning(...) }
//   public struct IntLiteral: @unchecked Sendable, TokenElement { public let digits: String; public let radix: Int;
//   #warning(...) }
//   public struct EndOfFile:  @unchecked Sendable, TokenElement { #warning(...) }
//

public protocol TokenElement: Sendable {
    var tokenText: String { get }
}

public enum TokenExample {
    @GADT
    public enum TokenKind: @unchecked Sendable, TokenElement {
        case keyword(text: String)
        case intLiteral(digits: String, radix: Int)
        case endOfFile
    }
}

public extension TokenExample.TokenKind {
    var tokenText: String {
        "<TokenKind — use struct constructors>"
    }
}

public extension TokenExample.Keyword {
    var tokenText: String {
        text
    }
}

public extension TokenExample.IntLiteral {
    var tokenText: String {
        radix == 16 ? "0x\(digits)" : digits
    }
}

public extension TokenExample.EndOfFile {
    var tokenText: String {
        "<eof>"
    }
}

// MARK: - Runnable example

public func runGADTExamples() {
    print("=== @GADT — Live Macro Examples ===")
    print()
    print("Build warnings above (in Xcode's Issue Navigator) are the #warning stubs")
    print("that @GADT generates inside each struct body. They fire unconditionally —")
    print("implementing the protocol conformance does not suppress them.")
    print()

    // MARK: 1. Shape discriminant

    let shapes: [any ShapeKind] = [
        ShapeExample.Circle(radius: 3), // struct Circle:   let radius: Double
        ShapeExample.Rect(width: 4, height: 5), // struct Rect:     let width, height: Double
        ShapeExample.Point(), // struct Point:    no stored properties
    ]
    print("1. Shape discriminant — case → PascalCase struct, stored properties:")
    for s in shapes {
        print("   \(s.summary)   area ≈ \(String(format: "%.2f", s.area))")
    }
    print()

    // MARK: 2. Expression evaluator — `any P` associated values

    // Add and Negate have `any ExprNode` stored properties (existential, heap-allocated).
    // The types are not generic — @GADT only generates generic params from `some P`.
    let expr = ExprExample.Add(
        lhs: ExprExample.Negate(operand: ExprExample.Lit(value: 5)),
        rhs: ExprExample.Lit(value: 3)
    )
    print("2. Expression evaluator — `any ExprNode` (existential stored properties):")
    print("   Type:   ExprExample.Add   (no generic params — use `some` for generics)")
    print("   (-5 + 3) = \(expr.eval())")
    print()

    // MARK: 3. Access modifier + @unchecked Sendable propagation

    let tokens: [any TokenElement] = [
        TokenExample.Keyword(text: "func"),
        TokenExample.IntLiteral(digits: "FF", radix: 16),
        TokenExample.EndOfFile(),
    ]
    print("3. Token type — public access + @unchecked Sendable propagated to structs:")
    for t in tokens {
        print("   \(t.tokenText)")
    }
    print()

    // MARK: Summary

    print("@GADT GENERATES:")
    print("  ✓ One struct per case — case name → PascalCase struct name")
    print("  ✓ Stored `let` properties from named associated-value parameters")
    print("  ✓ Access modifier propagated to structs and stored properties")
    print("  ✓ All inheritance-clause entries (@unchecked Sendable, etc.) propagated")
    print("  ✓ Enum case constructors deprecated in favour of struct APIs")
    print("  ✓ #warning stub inside each struct (unconditional, visible until conformances filled in)")
    print()
    print("@GADT CANNOT:")
    print("  ✗ Implement protocol requirements — only #warning stubs (you fill these in)")
    print("  ✗ Apply at global scope — enum must be nested inside a type")
    print("  ✗ Apply to structs or classes — enum only")
    print("  ✗ Work without ≥1 non-system protocol in the inheritance clause")
    print("  ✗ Implement the namespace enum's own protocol conformance — you must add it")
    print("  ✗ Use `some P` in case associated-value positions (not valid Swift 6);")
    print("    use `any P` for existential stored properties, or write structs by hand")
    print("    for the generic/stack-allocated version")
    print("  ✗ Suppress its own #warning — the directive is unconditional")
    print()
}
