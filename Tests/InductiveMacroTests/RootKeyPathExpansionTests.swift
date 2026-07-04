import InductiveKeyPathMacros
import MacroTesting
import MacroTestUtils
import Testing

@Suite(
    "InductiveAttachedMacro rootKeyPath: expansion",
    .macros(["Inductive": InductiveAttachedMacro.self], record: RecordingUtilities.recordMode)
)
struct RootKeyPathExpansionTests {

    // MARK: - Happy-path expansion

    @Test func oneHop_singleNestedStruct() {
        assertMacro {
            """
            @Inductive(rootKeyPath: \\Company.division)
            public struct Foo {}
            """
        } expansion: {
            """
            public struct Foo {

                public typealias Root = Company

                public struct Division: DependentTypes {
                    public static let value = InductiveKeyPath(keyPath: \\Company.division)
                }
            }

            extension Foo: DependentTypes {
                #keypath("value", \\Company.division, access: .public, static: true)
                public static let keyPath = \\Root.division
                var next: D.Next.Type {
                    D.Next.self
                }
            }
            """
        }
    }

    @Test func twoHop_twoNestedStructs() {
        assertMacro {
            """
            @Inductive(rootKeyPath: \\Company.division.region)
            public struct Foo {}
            """
        } expansion: {
            """
            public struct Foo {

                public typealias Root = Company

                public struct Division: DependentTypes {
                    public static let value = InductiveKeyPath(keyPath: \\Company.division)
                    public struct Region: DependentTypes {
                        public static let value = InductiveKeyPath(\\Company.division, \\.region)
                    }
                }
            }

            extension Foo: DependentTypes {
                #keypath("value", \\Company.division.region, access: .public, static: true)
                public static let keyPath = \\Root.division.region
                var next: D.Next.Type {
                    D.Next.self
                }
            }
            """
        }
    }

    @Test func threeHop_threeNestedStructs() {
        assertMacro {
            """
            @Inductive(rootKeyPath: \\Company.division.region.hub)
            public struct CompanyToHub {}
            """
        } expansion: {
            """
            public struct CompanyToHub {

                public typealias Root = Company

                public struct Division: DependentTypes {
                    public static let value = InductiveKeyPath(keyPath: \\Company.division)
                    public struct Region: DependentTypes {
                        public static let value = InductiveKeyPath(\\Company.division, \\.region)
                        public struct Hub: DependentTypes {
                            public static let value = InductiveKeyPath(\\Company.division, InductiveKeyPath(\\.region, \\.hub))
                        }
                    }
                }
            }

            extension CompanyToHub: DependentTypes {
                #keypath("value", \\Company.division.region.hub, access: .public, static: true)
                public static let keyPath = \\Root.division.region.hub
                var next: D.Next.Type {
                    D.Next.self
                }
            }
            """
        }
    }

    @Test func explicitNames_overridesUpperCamelCase() {
        assertMacro {
            """
            @Inductive(rootKeyPath: \\Company.division.region, names: ["Div", "Reg"])
            public struct Foo {}
            """
        } expansion: {
            """
            public struct Foo {

                public typealias Root = Company

                public struct Div: DependentTypes {
                    public static let value = InductiveKeyPath(keyPath: \\Company.division)
                    public struct Reg: DependentTypes {
                        public static let value = InductiveKeyPath(\\Company.division, \\.region)
                    }
                }
            }

            extension Foo: DependentTypes {
                #keypath("value", \\Company.division.region, access: .public, static: true)
                public static let keyPath = \\Root.division.region
                var next: D.Next.Type {
                    D.Next.self
                }
            }
            """
        }
    }

    // MARK: - Diagnostics

    @Test func wrongNamesCount_emitsDiagnostic() {
        assertMacro {
            """
            @Inductive(rootKeyPath: \\Company.division.region.hub, names: ["A", "B"])
            public struct Foo {}
            """
        } diagnostics: {
            """
            @Inductive(rootKeyPath: \\Company.division.region.hub, names: ["A", "B"])
            ┬───────────────────────────────────────────────────────────────────────
            ╰─ 🛑 @Inductive(rootKeyPath:names:) requires exactly 3 name(s) — one per key path hop — but got 2
            public struct Foo {}
            """
        }
    }

    @Test func missingRootType_emitsDiagnostic() {
        assertMacro {
            """
            @Inductive(rootKeyPath: \\.division.region)
            public struct Foo {}
            """
        } diagnostics: {
            """
            @Inductive(rootKeyPath: \\.division.region)
            ┬─────────────────────────────────────────
            ╰─ 🛑 @Inductive requires an explicit root type — use \\Root.property or @Inductive<Root>(rootKeyPath: \\.property)
            public struct Foo {}
            """
        }
    }

    // MARK: - Generic type-argument form

    @Test func genericArg_oneHop_singleNestedStruct() {
        assertMacro {
            """
            @Inductive<Company>(rootKeyPath: \\.division)
            public struct Foo {}
            """
        } expansion: {
            """
            public struct Foo {

                public typealias Root = Company

                public struct Division: DependentTypes {
                    public static let value = InductiveKeyPath(keyPath: \\Company.division)
                }
            }

            extension Foo: DependentTypes {
                #keypath("value", \\Company.division, access: .public, static: true)
                public static let keyPath = \\Root.division
                var next: D.Next.Type {
                    D.Next.self
                }
            }
            """
        }
    }

    @Test func genericArg_threeHop_threeNestedStructs() {
        assertMacro {
            """
            @Inductive<Company>(rootKeyPath: \\.division.region.hub)
            public struct CompanyToHub {}
            """
        } expansion: {
            """
            public struct CompanyToHub {

                public typealias Root = Company

                public struct Division: DependentTypes {
                    public static let value = InductiveKeyPath(keyPath: \\Company.division)
                    public struct Region: DependentTypes {
                        public static let value = InductiveKeyPath(\\Company.division, \\.region)
                        public struct Hub: DependentTypes {
                            public static let value = InductiveKeyPath(\\Company.division, InductiveKeyPath(\\.region, \\.hub))
                        }
                    }
                }
            }

            extension CompanyToHub: DependentTypes {
                #keypath("value", \\Company.division.region.hub, access: .public, static: true)
                public static let keyPath = \\Root.division.region.hub
                var next: D.Next.Type {
                    D.Next.self
                }
            }
            """
        }
    }

    @Test func genericArg_withExplicitNames() {
        assertMacro {
            """
            @Inductive<Company>(rootKeyPath: \\.division.region, names: ["Div", "Reg"])
            public struct Foo {}
            """
        } expansion: {
            """
            public struct Foo {

                public typealias Root = Company

                public struct Div: DependentTypes {
                    public static let value = InductiveKeyPath(keyPath: \\Company.division)
                    public struct Reg: DependentTypes {
                        public static let value = InductiveKeyPath(\\Company.division, \\.region)
                    }
                }
            }

            extension Foo: DependentTypes {
                #keypath("value", \\Company.division.region, access: .public, static: true)
                public static let keyPath = \\Root.division.region
                var next: D.Next.Type {
                    D.Next.self
                }
            }
            """
        }
    }

    @Test func attachedToClass_emitsDiagnostic() {
        assertMacro {
            """
            @Inductive(rootKeyPath: \\Company.division)
            public class BadTarget {}
            """
        } diagnostics: {
            """
            @Inductive(rootKeyPath: \\Company.division)
            ┬─────────────────────────────────────────
            ╰─ 🛑 @Inductive can only be applied to a struct
            public class BadTarget {}
            """
        }
    }
}
