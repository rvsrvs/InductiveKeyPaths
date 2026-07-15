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
            "InductiveKeyPath(keyPath: \\Base1.i, name: \"i\")"
        }
    }

    @Test
    func twoComponents() {
        assertMacro {
            "#inductive(\\Parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath(\\Parent1.base1, name: \"base1\", \\.i, name: \"i\")"
        }
    }

    @Test
    func threeComponents() {
        assertMacro {
            "#inductive(\\GrandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath(\\GrandParent.parent1, name: \"parent1\", InductiveKeyPath(\\.base1, name: \"base1\", \\.i, name: \"i\"))"
        }
    }

    @Test
    func sixComponents_triggersRecursiveTail() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath(\\PrimalAncestor.ancestor, name: \"ancestor\", InductiveKeyPath(\\.greatGrandParent, name: \"greatGrandParent\", InductiveKeyPath(\\.grandParent, name: \"grandParent\", InductiveKeyPath(\\.parent1, name: \"parent1\", InductiveKeyPath(\\.base1, name: \"base1\", \\.i, name: \"i\")))))"
        }
    }

    /// 7 components: six nested levels, the deepest terminating in a 2-arg leaf call.
    /// Verifies the generate() recursive case steps by 1 at every level.
    @Test
    func sevenComponents_twoComponentTail() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.s.dummy)"
        } expansion: {
            "InductiveKeyPath(\\PrimalAncestor.ancestor, name: \"ancestor\", InductiveKeyPath(\\.greatGrandParent, name: \"greatGrandParent\", InductiveKeyPath(\\.grandParent, name: \"grandParent\", InductiveKeyPath(\\.parent1, name: \"parent1\", InductiveKeyPath(\\.base1, name: \"base1\", InductiveKeyPath(\\.s, name: \"s\", \\.dummy, name: \"dummy\"))))))"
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
    "InductiveDeclMacro expansion",
    .macros(["inductiveDecl": InductiveDeclMacro.self], record: RecordingUtilities.recordMode)
)
struct InductiveDeclMacroExpansionTests {
    @Test
    func singleHop_leaf() {
        assertMacro {
            """
            #inductiveDecl("division", \\Company.division)
            """
        } expansion: {
            """
            let division = InductiveKeyPath(keyPath: \\Company.division, name: "division")
            """
        }
    }

    @Test
    func memberTypeRoot_singleComponent_usesIdentityBranch() {
        assertMacro {
            """
            #inductiveDecl("value", \\D.Next.region, access: .public, static: true)
            """
        } expansion: {
            """
            public static let value = InductiveKeyPath(\\D.Next.self, name: "self", \\.region, name: "region")
            """
        }
    }

    @Test
    func deepMemberTypeRoot_multipleTypeSegments_usesIdentityBranch() {
        assertMacro {
            """
            #inductiveDecl("value", \\D.Next.Next.something, access: .public, static: true)
            """
        } expansion: {
            """
            public static let value = InductiveKeyPath(\\D.Next.Next.self, name: "self", \\.something, name: "something")
            """
        }
    }

    @Test
    func twoHop() {
        assertMacro {
            """
            #inductiveDecl("region", \\Company.division.region)
            """
        } expansion: {
            """
            let region = InductiveKeyPath(\\Company.division, name: "division", \\.region, name: "region")
            """
        }
    }

    @Test
    func fourHop() {
        assertMacro {
            """
            #inductiveDecl("hubCity", \\Company.division.region.hub.city)
            """
        } expansion: {
            """
            let hubCity = InductiveKeyPath(\\Company.division, name: "division", InductiveKeyPath(\\.region, name: "region", InductiveKeyPath(\\.hub, name: "hub", \\.city, name: "city")))
            """
        }
    }

    @Test
    func sixHop_withPublicAccess() {
        assertMacro {
            """
            #inductiveDecl("headcount", \\Company.division.region.hub.department.team.headcount, access: .public)
            """
        } expansion: {
            """
            public let headcount = InductiveKeyPath(\\Company.division, name: "division", InductiveKeyPath(\\.region, name: "region", InductiveKeyPath(\\.hub, name: "hub", InductiveKeyPath(\\.department, name: "department", InductiveKeyPath(\\.team, name: "team", \\.headcount, name: "headcount")))))
            """
        }
    }

    @Test
    func internalAccess_omitsModifier() {
        assertMacro {
            """
            #inductiveDecl("region", \\Company.division.region, access: .internal)
            """
        } expansion: {
            """
            let region = InductiveKeyPath(\\Company.division, name: "division", \\.region, name: "region")
            """
        }
    }

    @Test
    func static_noAccess() {
        assertMacro {
            """
            #inductiveDecl("region", \\Company.division.region, static: true)
            """
        } expansion: {
            """
            static let region = InductiveKeyPath(\\Company.division, name: "division", \\.region, name: "region")
            """
        }
    }

    @Test
    func static_withPublicAccess() {
        assertMacro {
            """
            #inductiveDecl("hubCity", \\Company.division.region.hub.city, access: .public, static: true)
            """
        } expansion: {
            """
            public static let hubCity = InductiveKeyPath(\\Company.division, name: "division", InductiveKeyPath(\\.region, name: "region", InductiveKeyPath(\\.hub, name: "hub", \\.city, name: "city")))
            """
        }
    }

    @Test
    func static_withInternalAccess_omitsModifier() {
        assertMacro {
            """
            #inductiveDecl("region", \\Company.division.region, access: .internal, static: true)
            """
        } expansion: {
            """
            static let region = InductiveKeyPath(\\Company.division, name: "division", \\.region, name: "region")
            """
        }
    }

    @Test
    func static_false_producesLet() {
        assertMacro {
            """
            #inductiveDecl("region", \\Company.division.region, static: false)
            """
        } expansion: {
            """
            let region = InductiveKeyPath(\\Company.division, name: "division", \\.region, name: "region")
            """
        }
    }

    @Test
    func missingRootType_emitsDiagnostic() {
        assertMacro {
            """
            #inductiveDecl("region", \\.division.region)
            """
        } diagnostics: {
            """
            #inductiveDecl("region", \\.division.region)
            ╰─ 🛑 #inductiveDecl requires an explicit root type, e.g. \\Root.a not \\.a
            """
        }
    }
}
