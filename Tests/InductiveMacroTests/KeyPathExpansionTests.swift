import MacroTesting
import MacroTestUtils
import OpticsMacros
import Testing

@Suite(
    "LensAttachedMacro keyPath: expansion",
    .macros(["Lens": LensAttachedMacro.self], record: RecordingUtilities.recordMode)
)
struct KeyPathExpansionTests {
    // MARK: - Happy-path expansion

    @Test
    func oneHop_singleNestedStruct() {
        assertMacro {
            """
            @Lens(keyPath: \\Company.division)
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
                    public static let components: [String] = ["division", ]
                }
            }

            extension Foo: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Root.self
                public static let keyPath = \Root.division
                public typealias Predecessor = Root
                public typealias Next = Division.Value
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Root.self
                public static let components: [String] = []
            }
            """#
        }
    }

    @Test
    func twoHop_twoNestedStructs() {
        assertMacro {
            """
            @Lens(keyPath: \\Company.division.region)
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
                    public static let components: [String] = ["division", ]
                    public struct Region: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                        public typealias Root = Division.Root
                        public typealias Predecessor = Division.Value
                        public typealias Value = D.Value
                        public typealias Next = Never
                        public static let value = \Root.division.region
                        nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Division.Value.region
                        public static let components: [String] = ["division", "region", ]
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
                public static let components: [String] = []
            }
            """#
        }
    }

    @Test
    func threeHop_threeNestedStructs() {
        assertMacro {
            """
            @Lens(keyPath: \\Company.division.region.hub)
            public struct CompanyDivisionRegionHub {}
            """
        } expansion: {
            #"""
            public struct CompanyDivisionRegionHub {

                public typealias Root = Company

                public struct Division: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                    public typealias Root = CompanyDivisionRegionHub.Root
                    public typealias Predecessor = Company
                    public typealias Value = D.Value
                    public typealias Next = Region.D.Value
                    public static let value = \Root.division
                    nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Company.division
                    public static let components: [String] = ["division", ]
                    public struct Region: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                        public typealias Root = Division.Root
                        public typealias Predecessor = Division.Value
                        public typealias Value = D.Value
                        public typealias Next = Hub.D.Value
                        public static let value = \Root.division.region
                        nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Division.Value.region
                        public static let components: [String] = ["division", "region", ]
                        public struct Hub: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                            public typealias Root = Region.Root
                            public typealias Predecessor = Region.Value
                            public typealias Value = D.Value
                            public typealias Next = Never
                            public static let value = \Root.division.region.hub
                            nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Region.Value.hub
                            public static let components: [String] = ["division", "region", "hub", ]
                        }
                    }
                }
            }

            extension CompanyDivisionRegionHub: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Root.self
                public static let keyPath = \Root.division.region.hub
                public typealias Predecessor = Root
                public typealias Next = Division.Value
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Root.self
                public static let components: [String] = []
            }
            """#
        }
    }

    @Test
    func explicitNames_overridesUpperCamelCase() {
        assertMacro {
            """
            @Lens(keyPath: \\Company.division.region, names: ["Div", "Reg"])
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
                    public static let components: [String] = ["division", ]
                    public struct Reg: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                        public typealias Root = Div.Root
                        public typealias Predecessor = Div.Value
                        public typealias Value = D.Value
                        public typealias Next = Never
                        public static let value = \Root.division.region
                        nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Div.Value.region
                        public static let components: [String] = ["division", "region", ]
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
                public static let components: [String] = []
            }
            """#
        }
    }

    // MARK: - Diagnostics

    @Test
    func wrongNamesCount_emitsDiagnostic() {
        assertMacro {
            """
            @Lens(keyPath: \\Company.division.region.hub, names: ["A", "B"])
            public struct Foo {}
            """
        } diagnostics: {
            """
            @Lens(keyPath: \\Company.division.region.hub, names: ["A", "B"])
            ┬──────────────────────────────────────────────────────────────
            ╰─ 🛑 @Lens(keyPath:names:) requires exactly 3 name(s) — one per key path hop — but got 2
            public struct Foo {}
            """
        }
    }

    @Test
    func missingRootType_emitsDiagnostic() {
        assertMacro {
            """
            @Lens(keyPath: \\.division.region)
            public struct Foo {}
            """
        } diagnostics: {
            """
            @Lens(keyPath: \\.division.region)
            ┬────────────────────────────────
            ╰─ 🛑 @Lens requires an explicit root type — use \\Root.property or @Lens<Root>(keyPath: \\.property)
            public struct Foo {}
            """
        }
    }

    // MARK: - Generic type-argument form

    @Test
    func genericArg_oneHop_singleNestedStruct() {
        assertMacro {
            """
            @Lens<Company>(keyPath: \\.division)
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
                    public static let components: [String] = ["division", ]
                }
            }

            extension Foo: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Root.self
                public static let keyPath = \Root.division
                public typealias Predecessor = Root
                public typealias Next = Division.Value
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Root.self
                public static let components: [String] = []
            }
            """#
        }
    }

    @Test
    func genericArg_threeHop_threeNestedStructs() {
        assertMacro {
            """
            @Lens<Company>(keyPath: \\.division.region.hub)
            public struct CompanyDivisionRegionHub {}
            """
        } expansion: {
            #"""
            public struct CompanyDivisionRegionHub {

                public typealias Root = Company

                public struct Division: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                    public typealias Root = CompanyDivisionRegionHub.Root
                    public typealias Predecessor = Company
                    public typealias Value = D.Value
                    public typealias Next = Region.D.Value
                    public static let value = \Root.division
                    nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Company.division
                    public static let components: [String] = ["division", ]
                    public struct Region: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                        public typealias Root = Division.Root
                        public typealias Predecessor = Division.Value
                        public typealias Value = D.Value
                        public typealias Next = Hub.D.Value
                        public static let value = \Root.division.region
                        nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Division.Value.region
                        public static let components: [String] = ["division", "region", ]
                        public struct Hub: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                            public typealias Root = Region.Root
                            public typealias Predecessor = Region.Value
                            public typealias Value = D.Value
                            public typealias Next = Never
                            public static let value = \Root.division.region.hub
                            nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Region.Value.hub
                            public static let components: [String] = ["division", "region", "hub", ]
                        }
                    }
                }
            }

            extension CompanyDivisionRegionHub: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Root.self
                public static let keyPath = \Root.division.region.hub
                public typealias Predecessor = Root
                public typealias Next = Division.Value
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Root.self
                public static let components: [String] = []
            }
            """#
        }
    }

    @Test
    func genericArg_withExplicitNames() {
        assertMacro {
            """
            @Lens<Company>(keyPath: \\.division.region, names: ["Div", "Reg"])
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
                    public static let components: [String] = ["division", ]
                    public struct Reg: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                        public typealias Root = Div.Root
                        public typealias Predecessor = Div.Value
                        public typealias Value = D.Value
                        public typealias Next = Never
                        public static let value = \Root.division.region
                        nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Div.Value.region
                        public static let components: [String] = ["division", "region", ]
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
                public static let components: [String] = []
            }
            """#
        }
    }

    @Test
    func attachedToClass_emitsDiagnostic() {
        assertMacro {
            """
            @Lens(keyPath: \\Company.division)
            public class BadTarget {}
            """
        } diagnostics: {
            """
            @Lens(keyPath: \\Company.division)
            ┬────────────────────────────────
            ╰─ 🛑 @Lens can only be applied to a struct
            public class BadTarget {}
            """
        }
    }
}
