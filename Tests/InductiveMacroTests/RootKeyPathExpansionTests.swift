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

    @Test
    func oneHop_singleNestedStruct() {
        assertMacro {
            """
            @Inductive(rootKeyPath: \\Company.division)
            public struct Foo {}
            """
        } expansion: {
            #"""
            public struct Foo {

                public typealias Root = Company

                public struct Division: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                    public typealias Root = Foo.Root
                    public typealias Predecessor = Company
                    public typealias Value = D.Value
                    public typealias Next = Never
                    public static let value = \Root.division
                    nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Company.division
                    nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                        \Company.division,
                    ]
                }
            }

            extension Foo: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Root.self
                public static let keyPath = \Root.division
                public typealias Predecessor = Root
                public typealias Next = Division.Value
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Root.self
                nonisolated(unsafe) public static let components: [AnyKeyPath] = []
            }
            """#
        }
    }

    @Test
    func twoHop_twoNestedStructs() {
        assertMacro {
            """
            @Inductive(rootKeyPath: \\Company.division.region)
            public struct Foo {}
            """
        } expansion: {
            #"""
            public struct Foo {

                public typealias Root = Company

                public struct Division: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                    public typealias Root = Foo.Root
                    public typealias Predecessor = Company
                    public typealias Value = D.Value
                    public typealias Next = Region.D.Value
                    public static let value = \Root.division
                    nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Company.division
                    nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                        \Company.division,
                    ]
                    public struct Region: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                        public typealias Root = Division.Root
                        public typealias Predecessor = Division.Value
                        public typealias Value = D.Value
                        public typealias Next = Never
                        public static let value = \Root.division.region
                        nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Division.Value.region
                        nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                            \Company.division,
                            \Division.Value.region,
                        ]
                    }
                }
            }

            extension Foo: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Root.self
                public static let keyPath = \Root.division.region
                public typealias Predecessor = Root
                public typealias Next = Division.Value
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Root.self
                nonisolated(unsafe) public static let components: [AnyKeyPath] = []
            }
            """#
        }
    }

    @Test
    func threeHop_threeNestedStructs() {
        assertMacro {
            """
            @Inductive(rootKeyPath: \\Company.division.region.hub)
            public struct CompanyToHub {}
            """
        } expansion: {
            #"""
            public struct CompanyToHub {

                public typealias Root = Company

                public struct Division: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                    public typealias Root = CompanyToHub.Root
                    public typealias Predecessor = Company
                    public typealias Value = D.Value
                    public typealias Next = Region.D.Value
                    public static let value = \Root.division
                    nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Company.division
                    nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                        \Company.division,
                    ]
                    public struct Region: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                        public typealias Root = Division.Root
                        public typealias Predecessor = Division.Value
                        public typealias Value = D.Value
                        public typealias Next = Hub.D.Value
                        public static let value = \Root.division.region
                        nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Division.Value.region
                        nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                            \Company.division,
                            \Division.Value.region,
                        ]
                        public struct Hub: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                            public typealias Root = Region.Root
                            public typealias Predecessor = Region.Value
                            public typealias Value = D.Value
                            public typealias Next = Never
                            public static let value = \Root.division.region.hub
                            nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Region.Value.hub
                            nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                                \Company.division,
                                \Division.Value.region,
                                \Region.Value.hub,
                            ]
                        }
                    }
                }
            }

            extension CompanyToHub: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Root.self
                public static let keyPath = \Root.division.region.hub
                public typealias Predecessor = Root
                public typealias Next = Division.Value
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Root.self
                nonisolated(unsafe) public static let components: [AnyKeyPath] = []
            }
            """#
        }
    }

    @Test
    func explicitNames_overridesUpperCamelCase() {
        assertMacro {
            """
            @Inductive(rootKeyPath: \\Company.division.region, names: ["Div", "Reg"])
            public struct Foo {}
            """
        } expansion: {
            #"""
            public struct Foo {

                public typealias Root = Company

                public struct Div: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                    public typealias Root = Foo.Root
                    public typealias Predecessor = Company
                    public typealias Value = D.Value
                    public typealias Next = Reg.D.Value
                    public static let value = \Root.division
                    nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Company.division
                    nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                        \Company.division,
                    ]
                    public struct Reg: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                        public typealias Root = Div.Root
                        public typealias Predecessor = Div.Value
                        public typealias Value = D.Value
                        public typealias Next = Never
                        public static let value = \Root.division.region
                        nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Div.Value.region
                        nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                            \Company.division,
                            \Div.Value.region,
                        ]
                    }
                }
            }

            extension Foo: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Root.self
                public static let keyPath = \Root.division.region
                public typealias Predecessor = Root
                public typealias Next = Div.Value
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Root.self
                nonisolated(unsafe) public static let components: [AnyKeyPath] = []
            }
            """#
        }
    }

    // MARK: - Diagnostics

    @Test
    func wrongNamesCount_emitsDiagnostic() {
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

    @Test
    func missingRootType_emitsDiagnostic() {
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

    @Test
    func genericArg_oneHop_singleNestedStruct() {
        assertMacro {
            """
            @Inductive<Company>(rootKeyPath: \\.division)
            public struct Foo {}
            """
        } expansion: {
            #"""
            public struct Foo {

                public typealias Root = Company

                public struct Division: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                    public typealias Root = Foo.Root
                    public typealias Predecessor = Company
                    public typealias Value = D.Value
                    public typealias Next = Never
                    public static let value = \Root.division
                    nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Company.division
                    nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                        \Company.division,
                    ]
                }
            }

            extension Foo: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Root.self
                public static let keyPath = \Root.division
                public typealias Predecessor = Root
                public typealias Next = Division.Value
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Root.self
                nonisolated(unsafe) public static let components: [AnyKeyPath] = []
            }
            """#
        }
    }

    @Test
    func genericArg_threeHop_threeNestedStructs() {
        assertMacro {
            """
            @Inductive<Company>(rootKeyPath: \\.division.region.hub)
            public struct CompanyToHub {}
            """
        } expansion: {
            #"""
            public struct CompanyToHub {

                public typealias Root = Company

                public struct Division: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                    public typealias Root = CompanyToHub.Root
                    public typealias Predecessor = Company
                    public typealias Value = D.Value
                    public typealias Next = Region.D.Value
                    public static let value = \Root.division
                    nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Company.division
                    nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                        \Company.division,
                    ]
                    public struct Region: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                        public typealias Root = Division.Root
                        public typealias Predecessor = Division.Value
                        public typealias Value = D.Value
                        public typealias Next = Hub.D.Value
                        public static let value = \Root.division.region
                        nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Division.Value.region
                        nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                            \Company.division,
                            \Division.Value.region,
                        ]
                        public struct Hub: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                            public typealias Root = Region.Root
                            public typealias Predecessor = Region.Value
                            public typealias Value = D.Value
                            public typealias Next = Never
                            public static let value = \Root.division.region.hub
                            nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Region.Value.hub
                            nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                                \Company.division,
                                \Division.Value.region,
                                \Region.Value.hub,
                            ]
                        }
                    }
                }
            }

            extension CompanyToHub: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Root.self
                public static let keyPath = \Root.division.region.hub
                public typealias Predecessor = Root
                public typealias Next = Division.Value
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Root.self
                nonisolated(unsafe) public static let components: [AnyKeyPath] = []
            }
            """#
        }
    }

    @Test
    func genericArg_withExplicitNames() {
        assertMacro {
            """
            @Inductive<Company>(rootKeyPath: \\.division.region, names: ["Div", "Reg"])
            public struct Foo {}
            """
        } expansion: {
            #"""
            public struct Foo {

                public typealias Root = Company

                public struct Div: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                    public typealias Root = Foo.Root
                    public typealias Predecessor = Company
                    public typealias Value = D.Value
                    public typealias Next = Reg.D.Value
                    public static let value = \Root.division
                    nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Company.division
                    nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                        \Company.division,
                    ]
                    public struct Reg: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                        public typealias Root = Div.Root
                        public typealias Predecessor = Div.Value
                        public typealias Value = D.Value
                        public typealias Next = Never
                        public static let value = \Root.division.region
                        nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Div.Value.region
                        nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                            \Company.division,
                            \Div.Value.region,
                        ]
                    }
                }
            }

            extension Foo: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Root.self
                public static let keyPath = \Root.division.region
                public typealias Predecessor = Root
                public typealias Next = Div.Value
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Root.self
                nonisolated(unsafe) public static let components: [AnyKeyPath] = []
            }
            """#
        }
    }

    @Test
    func attachedToClass_emitsDiagnostic() {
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
