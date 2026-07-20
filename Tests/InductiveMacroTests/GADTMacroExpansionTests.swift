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
}
