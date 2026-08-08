import MacroTesting
import MacroTestUtils
import OpticsMacros
import Testing

@Suite(
    "LensAttachedMacro keyPath: expansion",
    .macros(["Lens": LensAttachedMacro.self], record: RecordingUtilities.recordMode)
)
struct KeyPathExpansionTests {
    // MARK: - Happy-path expansion (writable by default)

    @Test
    func oneHop_leaf() {
        assertMacro {
            """
            @Lens(keyPath: \\Company.division)
            public struct Foo {}
            """
        } expansion: {
            """
            public struct Foo {}

            extension Foo: DependentTypes {
                public enum DivisionHop {
                }
                public static let value = InductiveWritableKeyPath.Leaf(step: \\Company.division, hopID: PathHopID(DivisionHop.self))
            }
            """
        }
    }

    @Test
    func twoHop_branch_wrapping_leaf() {
        assertMacro {
            """
            @Lens(keyPath: \\Company.division.region)
            public struct Foo {}
            """
        } expansion: {
            """
            public struct Foo {}

            extension Foo: DependentTypes {
                public enum DivisionHop {
                }
                public enum RegionHop {
                }
                public static let value = InductiveWritableKeyPath.Branch(step: \\Company.division, hopID: PathHopID(DivisionHop.self), tail: InductiveWritableKeyPath.Leaf(step: \\.region, hopID: PathHopID(RegionHop.self)))
            }
            """
        }
    }

    @Test
    func threeHop_branch_branch_leaf() {
        assertMacro {
            """
            @Lens(keyPath: \\Company.division.region.hub)
            public struct CompanyDivisionRegionHub {}
            """
        } expansion: {
            """
            public struct CompanyDivisionRegionHub {}

            extension CompanyDivisionRegionHub: DependentTypes {
                public enum DivisionHop {
                }
                public enum RegionHop {
                }
                public enum HubHop {
                }
                public static let value = InductiveWritableKeyPath.Branch(step: \\Company.division, hopID: PathHopID(DivisionHop.self), tail: InductiveWritableKeyPath.Branch(step: \\.region, hopID: PathHopID(RegionHop.self), tail: InductiveWritableKeyPath.Leaf(step: \\.hub, hopID: PathHopID(HubHop.self))))
            }
            """
        }
    }

    // MARK: - readOnly: opt-out (emits the read-only InductiveKeyPath getter family)

    @Test
    func readOnly_oneHop_leaf() {
        assertMacro {
            """
            @Lens(keyPath: \\Company.division, readOnly: true)
            public struct Foo {}
            """
        } expansion: {
            """
            public struct Foo {}

            extension Foo: DependentTypes {
                public enum DivisionHop {
                }
                public static let value = InductiveKeyPath.Leaf(step: \\Company.division, hopID: PathHopID(DivisionHop.self))
            }
            """
        }
    }

    @Test
    func readOnly_threeHop_branch_branch_leaf() {
        assertMacro {
            """
            @Lens(keyPath: \\Company.division.region.hub, readOnly: true)
            public struct CompanyDivisionRegionHub {}
            """
        } expansion: {
            """
            public struct CompanyDivisionRegionHub {}

            extension CompanyDivisionRegionHub: DependentTypes {
                public enum DivisionHop {
                }
                public enum RegionHop {
                }
                public enum HubHop {
                }
                public static let value = InductiveKeyPath.Branch(step: \\Company.division, hopID: PathHopID(DivisionHop.self), tail: InductiveKeyPath.Branch(step: \\.region, hopID: PathHopID(RegionHop.self), tail: InductiveKeyPath.Leaf(step: \\.hub, hopID: PathHopID(HubHop.self))))
            }
            """
        }
    }

    @Test
    func readOnly_false_emitsWritable() {
        assertMacro {
            """
            @Lens(keyPath: \\Company.division, readOnly: false)
            public struct Foo {}
            """
        } expansion: {
            """
            public struct Foo {}

            extension Foo: DependentTypes {
                public enum DivisionHop {
                }
                public static let value = InductiveWritableKeyPath.Leaf(step: \\Company.division, hopID: PathHopID(DivisionHop.self))
            }
            """
        }
    }

    // MARK: - Diagnostics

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

    @Test
    func nonLiteralReadOnly_emitsDiagnostic() {
        assertMacro {
            """
            @Lens(keyPath: \\Company.division, readOnly: someFlag)
            public struct Foo {}
            """
        } diagnostics: {
            #"""
            @Lens(keyPath: \Company.division, readOnly: someFlag)
                                                        ┬───────
                                                        ╰─ 🛑 @Lens readOnly: must be a boolean literal (true or false)
            public struct Foo {}
            """#
        }
    }

    // MARK: - Generic type-argument form

    @Test
    func genericArg_oneHop_leaf() {
        assertMacro {
            """
            @Lens<Company>(keyPath: \\.division)
            public struct Foo {}
            """
        } expansion: {
            """
            public struct Foo {}

            extension Foo: DependentTypes {
                public enum DivisionHop {
                }
                public static let value = InductiveWritableKeyPath.Leaf(step: \\Company.division, hopID: PathHopID(DivisionHop.self))
            }
            """
        }
    }

    @Test
    func genericArg_threeHop_branch_branch_leaf() {
        assertMacro {
            """
            @Lens<Company>(keyPath: \\.division.region.hub)
            public struct CompanyDivisionRegionHub {}
            """
        } expansion: {
            """
            public struct CompanyDivisionRegionHub {}

            extension CompanyDivisionRegionHub: DependentTypes {
                public enum DivisionHop {
                }
                public enum RegionHop {
                }
                public enum HubHop {
                }
                public static let value = InductiveWritableKeyPath.Branch(step: \\Company.division, hopID: PathHopID(DivisionHop.self), tail: InductiveWritableKeyPath.Branch(step: \\.region, hopID: PathHopID(RegionHop.self), tail: InductiveWritableKeyPath.Leaf(step: \\.hub, hopID: PathHopID(HubHop.self))))
            }
            """
        }
    }

    @Test
    func genericArg_readOnly_threeHop() {
        assertMacro {
            """
            @Lens<Company>(keyPath: \\.division.region.hub, readOnly: true)
            public struct CompanyDivisionRegionHub {}
            """
        } expansion: {
            """
            public struct CompanyDivisionRegionHub {}

            extension CompanyDivisionRegionHub: DependentTypes {
                public enum DivisionHop {
                }
                public enum RegionHop {
                }
                public enum HubHop {
                }
                public static let value = InductiveKeyPath.Branch(step: \\Company.division, hopID: PathHopID(DivisionHop.self), tail: InductiveKeyPath.Branch(step: \\.region, hopID: PathHopID(RegionHop.self), tail: InductiveKeyPath.Leaf(step: \\.hub, hopID: PathHopID(HubHop.self))))
            }
            """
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
