import InductiveKeyPathMacros
import MacroTesting
import MacroTestUtils
import Testing

@Suite(
    "InductiveMacro expansion",
    .macros([InductiveMacro.self], record: RecordingUtilities.recordMode)
)
struct InductiveMacroExpansionTests {
    @Test
    func leaf() {
        assertMacro {
            "#inductive(\\Base1.i)"
        } expansion: {
            "InductiveKeyPath(keyPath: \\Base1.i)"
        }
    }

    @Test
    func twoComponents() {
        assertMacro {
            "#inductive(\\Parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath(\\Parent1.base1, \\.i)"
        }
    }

    @Test
    func threeComponents() {
        assertMacro {
            "#inductive(\\GrandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath(\\GrandParent.parent1, InductiveKeyPath(\\.base1, \\.i))"
        }
    }

    @Test
    func sixComponents_triggersRecursiveTail() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath(\\PrimalAncestor.ancestor, InductiveKeyPath(\\.greatGrandParent, InductiveKeyPath(\\.grandParent, InductiveKeyPath(\\.parent1, InductiveKeyPath(\\.base1, \\.i)))))"
        }
    }

    /// 7 components: six nested levels, the deepest terminating in a 2-arg leaf call.
    /// Verifies the generate() recursive case steps by 1 at every level.
    @Test
    func sevenComponents_twoComponentTail() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.s.dummy)"
        } expansion: {
            "InductiveKeyPath(\\PrimalAncestor.ancestor, InductiveKeyPath(\\.greatGrandParent, InductiveKeyPath(\\.grandParent, InductiveKeyPath(\\.parent1, InductiveKeyPath(\\.base1, InductiveKeyPath(\\.s, \\.dummy))))))"
        }
    }

    /// Run once with MACRO_TESTING_RECORD=missing to capture the exact visual
    /// diagnostic string (source line + arrow markers + 🛑 message).
    @Test
    func missingRootType_emitsDiagnostic() {
        assertMacro {
            "#inductive(\\.parent1.base1.i)"
        } diagnostics: {
            """
            #inductive(\\.parent1.base1.i)
            ╰─ 🛑 #inductive requires an explicit root type, e.g. \\GrandParent.parent1 not \\.parent1
            """
        }
    }
}

@Suite(
    "KeyPathDeclarationMacro expansion",
    .macros(["keypath": KeypathMacro.self], record: RecordingUtilities.recordMode)
)
struct KeyPathDeclarationMacroExpansionTests {
    @Test
    func singleHop_leaf() {
        assertMacro {
            """
            #keypath("division", \\Company.division)
            """
        } expansion: {
            """
            let division = InductiveKeyPath(keyPath: \\Company.division)
            """
        }
    }

    @Test
    func memberTypeRoot_singleComponent_usesIdentityBranch() {
        assertMacro {
            """
            #keypath("value", \\D.Next.region, access: .public, static: true)
            """
        } expansion: {
            """
            public static let value = InductiveKeyPath(\\D.Next.self, \\.region)
            """
        }
    }

    @Test
    func deepMemberTypeRoot_multipleTypeSegments_usesIdentityBranch() {
        assertMacro {
            """
            #keypath("value", \\D.Next.Next.something, access: .public, static: true)
            """
        } expansion: {
            """
            public static let value = InductiveKeyPath(\\D.Next.Next.self, \\.something)
            """
        }
    }

    @Test
    func twoHop() {
        assertMacro {
            """
            #keypath("region", \\Company.division.region)
            """
        } expansion: {
            """
            let region = InductiveKeyPath(\\Company.division, \\.region)
            """
        }
    }

    @Test
    func fourHop() {
        assertMacro {
            """
            #keypath("hubCity", \\Company.division.region.hub.city)
            """
        } expansion: {
            """
            let hubCity = InductiveKeyPath(\\Company.division, InductiveKeyPath(\\.region, InductiveKeyPath(\\.hub, \\.city)))
            """
        }
    }

    @Test
    func sixHop_withPublicAccess() {
        assertMacro {
            """
            #keypath("headcount", \\Company.division.region.hub.department.team.headcount, access: .public)
            """
        } expansion: {
            """
            public let headcount = InductiveKeyPath(\\Company.division, InductiveKeyPath(\\.region, InductiveKeyPath(\\.hub, InductiveKeyPath(\\.department, InductiveKeyPath(\\.team, \\.headcount)))))
            """
        }
    }

    @Test
    func internalAccess_omitsModifier() {
        assertMacro {
            """
            #keypath("region", \\Company.division.region, access: .internal)
            """
        } expansion: {
            """
            let region = InductiveKeyPath(\\Company.division, \\.region)
            """
        }
    }

    @Test
    func static_noAccess() {
        assertMacro {
            """
            #keypath("region", \\Company.division.region, static: true)
            """
        } expansion: {
            """
            static let region = InductiveKeyPath(\\Company.division, \\.region)
            """
        }
    }

    @Test
    func static_withPublicAccess() {
        assertMacro {
            """
            #keypath("hubCity", \\Company.division.region.hub.city, access: .public, static: true)
            """
        } expansion: {
            """
            public static let hubCity = InductiveKeyPath(\\Company.division, InductiveKeyPath(\\.region, InductiveKeyPath(\\.hub, \\.city)))
            """
        }
    }

    @Test
    func static_withInternalAccess_omitsModifier() {
        assertMacro {
            """
            #keypath("region", \\Company.division.region, access: .internal, static: true)
            """
        } expansion: {
            """
            static let region = InductiveKeyPath(\\Company.division, \\.region)
            """
        }
    }

    @Test
    func static_false_producesLet() {
        assertMacro {
            """
            #keypath("region", \\Company.division.region, static: false)
            """
        } expansion: {
            """
            let region = InductiveKeyPath(\\Company.division, \\.region)
            """
        }
    }

    @Test
    func missingRootType_emitsDiagnostic() {
        assertMacro {
            """
            #keypath("region", \\.division.region)
            """
        } diagnostics: {
            """
            #keypath("region", \\.division.region)
            ╰─ 🛑 #keypath requires an explicit root type, e.g. \\Root.a not \\.a
            """
        }
    }
}

@Suite(
    "InductiveAttachedMacro expansion",
    .macros(["Inductive": InductiveAttachedMacro.self], record: RecordingUtilities.recordMode)
)
struct InductiveAttachedMacroExpansionTests {
    @Test
    func hubCity_fourHop() {
        assertMacro {
            """
            @Inductive(keyPath: \\Company.division.region.hub.city)
            public struct HubCity {}
            """
        } expansion: {
            #"""
            public struct HubCity {}

            extension HubCity: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Company.division.region.hub.city
                public typealias Root = Company
                public typealias Predecessor = Company
                public typealias Next = Never
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Company.division.region.hub.city
                nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                    \Company.division.region.hub.city,
                ]
            }
            """#
        }
    }

    @Test
    func singleHop() {
        assertMacro {
            """
            @Inductive(keyPath: \\Company.division)
            public struct CompanyDivision {}
            """
        } expansion: {
            #"""
            public struct CompanyDivision {}

            extension CompanyDivision: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Company.division
                public typealias Root = Company
                public typealias Predecessor = Company
                public typealias Next = Never
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Company.division
                nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                    \Company.division,
                ]
            }
            """#
        }
    }

    /// Verifies that multi-hop keyPath: form uses Option A: components is a single-element
    /// array containing the full erased path (not per-hop decomposition).
    @Test
    func threeHop_flat_atomicComponents() {
        assertMacro {
            """
            @Inductive(keyPath: \\Company.division.region.hub)
            public struct CompanyToHubFlat {}
            """
        } expansion: {
            #"""
            public struct CompanyToHubFlat {}

            extension CompanyToHubFlat: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                public static let value = \Company.division.region.hub
                public typealias Root = Company
                public typealias Predecessor = Company
                public typealias Next = Never
                public typealias Value = D.Value
                nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Company.division.region.hub
                nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                    \Company.division.region.hub,
                ]
            }
            """#
        }
    }

    @Test
    func missingRootType_emitsDiagnostic() {
        assertMacro {
            """
            @Inductive(keyPath: \\.division.region)
            public struct HubCity {}
            """
        } diagnostics: {
            """
            @Inductive(keyPath: \\.division.region)
            ┬─────────────────────────────────────
            ╰─ 🛑 @Inductive requires an explicit root type — use \\Root.property or @Inductive<Root>(rootKeyPath: \\.property)
            public struct HubCity {}
            """
        }
    }

    @Test
    func attachedToClass_emitsDiagnostic() {
        assertMacro {
            """
            @Inductive(keyPath: \\Company.division)
            public class BadTarget {}
            """
        } diagnostics: {
            """
            @Inductive(keyPath: \\Company.division)
            ┬─────────────────────────────────────
            ╰─ 🛑 @Inductive can only be applied to a struct
            public class BadTarget {}
            """
        }
    }
}
