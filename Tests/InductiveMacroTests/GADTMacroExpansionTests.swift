import MacroTesting
import MacroTestUtils
import OpticsMacros
import Testing

// MARK: - GADTMacroExpansionTests

@Suite(
    "GADTMacro expansion",
    .macros(["GADT": GADTMacro.self], record: RecordingUtilities.recordMode)
)
struct GADTMacroExpansionTests {
    /// Verifies that @GADT applied to a two-case enum generates peer structs for each case.
    /// cons produces Cons<Element, Tail: TestListElement>; empty produces Empty<Element>.
    /// Both structs carry a #warning stub for protocol conformance.
    @Test
    func gadt_twoCaseEnum_generatesPeerStructs() {
        assertMacro {
            """
            @GADT
            enum TestList<Element>: TestListElement {
                case cons(head: Element, tail: some TestListElement<Element>)
                case empty
            }
            """
        } expansion: {
            """
            enum TestList<Element>: TestListElement {
                case cons(head: Element, tail: some TestListElement<Element>)
                case empty
            }

            struct Cons<Element, Tail: TestListElement>: TestListElement {

                let head: Element
                let tail: Tail

                #warning("Implement TestListElement conformance on Cons")
            }

            struct Empty<Element>: TestListElement {
                #warning("Implement TestListElement conformance on Empty")
            }

            extension TestList {
                // @GADT: the case constructors below are deprecated in favour of the generated peer structs.
                // Use the struct constructors (e.g. Cons(...), Empty(...)) rather than switch-on-enum.
                @available(*, deprecated, message: "Use the struct constructors instead of enum cases")
                static func cons(_ value: (Element, some TestListElement<Element>)) -> Never {
                    fatalError("Use struct constructors instead of enum cases")
                }
                static func empty() -> Never {
                    fatalError("Use struct constructors instead of enum cases")
                }
            }
            """
        }
    }

    /// Verifies that @GADT applied to a single-case enum generates one peer struct.
    @Test
    func gadt_singleCaseEnum_generatesOneStruct() {
        assertMacro {
            """
            @GADT
            enum Singleton<T>: SingletonProtocol {
                case value(item: T)
            }
            """
        } expansion: {
            """
            enum Singleton<T>: SingletonProtocol {
                case value(item: T)
            }

            struct Value<T>: SingletonProtocol {

                let item: T

                #warning("Implement SingletonProtocol conformance on Value")
            }

            extension Singleton {
                // @GADT: the case constructors below are deprecated in favour of the generated peer structs.
                // Use the struct constructors (e.g. Cons(...), Empty(...)) rather than switch-on-enum.
                @available(*, deprecated, message: "Use the struct constructors instead of enum cases")
                static func value(_ value: (T)) -> Never {
                    fatalError("Use struct constructors instead of enum cases")
                }
            }
            """
        }
    }

    /// Verifies that @GADT applied to an enum with a plain (non-opaque) associated-value
    /// constraint generates a struct with a stored property of that concrete type.
    @Test
    func gadt_enumWithConcreteAssociatedValue_generatesStoredProperty() {
        assertMacro {
            """
            @GADT
            enum Counter: CounterProtocol {
                case step(count: Int, label: String)
                case reset
            }
            """
        } expansion: {
            """
            enum Counter: CounterProtocol {
                case step(count: Int, label: String)
                case reset
            }

            struct Step: CounterProtocol {

                let count: Int
                let label: String

                #warning("Implement CounterProtocol conformance on Step")
            }

            struct Reset: CounterProtocol {
                #warning("Implement CounterProtocol conformance on Reset")
            }

            extension Counter {
                // @GADT: the case constructors below are deprecated in favour of the generated peer structs.
                // Use the struct constructors (e.g. Cons(...), Empty(...)) rather than switch-on-enum.
                @available(*, deprecated, message: "Use the struct constructors instead of enum cases")
                static func step(_ value: (Int, String)) -> Never {
                    fatalError("Use struct constructors instead of enum cases")
                }
                static func reset() -> Never {
                    fatalError("Use struct constructors instead of enum cases")
                }
            }
            """
        }
    }

    /// Verifies that @GADT on an enum with no non-system protocol in its inheritance clause
    /// emits an error diagnostic.
    @Test
    func gadt_noTargetProtocol_emitsError() {
        assertMacro {
            """
            @GADT
            enum Bare: Hashable {
                case one
            }
            """
        } diagnostics: {
            """
            @GADT
            ┬────
            ╰─ 🛑 @GADT: the enum's inheritance clause must contain at least one non-system protocol
            enum Bare: Hashable {
                case one
            }
            """
        }
    }

    /// Verifies that @GADT propagates the enum's `public` access modifier to each generated struct
    /// and to stored properties inside each struct.
    @Test
    func gadt_publicEnum_propagatesAccessToStructs() {
        assertMacro {
            """
            @GADT
            public enum ShapeKind<Param>: ShapeProtocol {
                case circle(radius: Param)
                case rect(width: Param, height: Param)
            }
            """
        } expansion: {
            """
            public enum ShapeKind<Param>: ShapeProtocol {
                case circle(radius: Param)
                case rect(width: Param, height: Param)
            }

            public struct Circle<Param>: ShapeProtocol {

                public let radius: Param

                #warning("Implement ShapeProtocol conformance on Circle")
            }

            public struct Rect<Param>: ShapeProtocol {

                public let width: Param
                public let height: Param

                #warning("Implement ShapeProtocol conformance on Rect")
            }

            extension ShapeKind {
                // @GADT: the case constructors below are deprecated in favour of the generated peer structs.
                // Use the struct constructors (e.g. Cons(...), Empty(...)) rather than switch-on-enum.
                @available(*, deprecated, message: "Use the struct constructors instead of enum cases")
                public static func circle(_ value: (Param)) -> Never {
                    fatalError("Use struct constructors instead of enum cases")
                }
                public static func rect(_ value: (Param, Param)) -> Never {
                    fatalError("Use struct constructors instead of enum cases")
                }
            }
            """
        }
    }

    /// Verifies that @GADT propagates extra conformances from the enum's inheritance clause
    /// (e.g. `@unchecked Sendable`) to each generated struct.
    @Test
    func gadt_extraConformances_propagatedToStructs() {
        assertMacro {
            """
            @GADT
            public enum NodeKind<Root, Value>: @unchecked Sendable, NodeProtocol {
                case leaf(value: Value)
                case branch(left: Value, right: Value)
            }
            """
        } expansion: {
            """
            public enum NodeKind<Root, Value>: @unchecked Sendable, NodeProtocol {
                case leaf(value: Value)
                case branch(left: Value, right: Value)
            }

            public struct Leaf<Root, Value>: @unchecked Sendable, NodeProtocol {

                public let value: Value

                #warning("Implement NodeProtocol conformance on Leaf")
            }

            public struct Branch<Root, Value>: @unchecked Sendable, NodeProtocol {

                public let left: Value
                public let right: Value

                #warning("Implement NodeProtocol conformance on Branch")
            }

            extension NodeKind {
                // @GADT: the case constructors below are deprecated in favour of the generated peer structs.
                // Use the struct constructors (e.g. Cons(...), Empty(...)) rather than switch-on-enum.
                @available(*, deprecated, message: "Use the struct constructors instead of enum cases")
                public static func leaf(_ value: (Value)) -> Never {
                    fatalError("Use struct constructors instead of enum cases")
                }
                public static func branch(_ value: (Value, Value)) -> Never {
                    fatalError("Use struct constructors instead of enum cases")
                }
            }
            """
        }
    }

    /// Verifies that @GADT generates `where` clauses for `some P<A>` opaque type args
    /// where the arg is NOT a bound enum generic parameter (i.e. a "free" type var).
    ///
    /// For `case branch(tail: some ListElement<Next>)` where `Next` is not in `<Element>`
    /// the macro emits `where Tail.Element == Next` (positional assoc-type mapping) and
    /// also adds `Next` as an unconstrained generic parameter so the where clause compiles.
    @Test
    func gadt_opaqueParamWithFreeTypeArg_emitsWhereClause() {
        assertMacro {
            """
            @GADT
            public enum MyList<Element>: @unchecked Sendable, ListElement {
                case leaf(item: Element)
                case branch(item: Element, tail: some ListElement<Next>)
            }
            """
        } expansion: {
            """
            public enum MyList<Element>: @unchecked Sendable, ListElement {
                case leaf(item: Element)
                case branch(item: Element, tail: some ListElement<Next>)
            }

            public struct Leaf<Element>: @unchecked Sendable, ListElement {

                public let item: Element

                #warning("Implement ListElement conformance on Leaf")
            }

            public struct Branch<Element, Tail: ListElement, Next>: @unchecked Sendable, ListElement
                where Tail.Element == Next {

                public let item: Element
                public let tail: Tail

                #warning("Implement ListElement conformance on Branch")
            }

            extension MyList {
                // @GADT: the case constructors below are deprecated in favour of the generated peer structs.
                // Use the struct constructors (e.g. Cons(...), Empty(...)) rather than switch-on-enum.
                @available(*, deprecated, message: "Use the struct constructors instead of enum cases")
                public static func leaf(_ value: (Element)) -> Never {
                    fatalError("Use struct constructors instead of enum cases")
                }
                public static func branch(_ value: (Element, some ListElement<Next>)) -> Never {
                    fatalError("Use struct constructors instead of enum cases")
                }
            }
            """
        }
    }
}
