import CasePathAlgebra
import ExampleModels
import KeyPathAlgebra
import OpticsAlgebra
import Testing

@Lens(keyPath: \Company.division.region.hub)
private struct CompanyDivisionRegionHub {}

@Suite("Mixed-path algebra — classifyMixed and >=~? / <=~? / >~? / <~? / ~=?")
struct MixedPathAlgebraTests {
    // MARK: - classifyMixed reflexivity

    @Test
    func classifyMixed_prismNode_reflexive() {
        #expect(classifyMixed(NetworkError.Prisms.TimeoutNode.self, NetworkError.Prisms.TimeoutNode.self) == .equal)
    }

    @Test
    func classifyMixed_lensNode_reflexive() {
        #expect(classifyMixed(CompanyDivisionRegionHub.Division.self, CompanyDivisionRegionHub.Division.self) == .equal)
    }

    // MARK: - Same-family prism: unrelated sibling cases

    @Test
    func classifyMixed_sameFamilyPrism_unrelatedCases() {
        #expect(classifyMixed(OrgUnit.Prisms.DivisionNode.self, OrgUnit.Prisms.ContractorNode.self) == .unrelated)
    }

    @Test
    func greaterThanOrEqualMixed_sameFamilyPrism_unrelated_returnsFalse() {
        #expect(!(OrgUnit.Prisms.DivisionNode.self >=~? OrgUnit.Prisms.ContractorNode.self))
    }

    @Test
    func tildeMixed_sameFamilyPrism_unrelated_returnsFalse() {
        #expect(!(OrgUnit.Prisms.DivisionNode.self ~=? OrgUnit.Prisms.ContractorNode.self))
    }

    // MARK: - Same-family lens: superpath / subpath

    @Test
    func classifyMixed_sameFamilyLens_superpath() {
        #expect(classifyMixed(CompanyDivisionRegionHub.self, CompanyDivisionRegionHub.Division.self) == .superpath)
    }

    @Test
    func greaterThanOrEqualMixed_sameFamilyLens_superpath() {
        #expect(CompanyDivisionRegionHub.self >=~? CompanyDivisionRegionHub.Division.self)
    }

    @Test
    func lessThanOrEqualMixed_sameFamilyLens_subpath() {
        #expect(CompanyDivisionRegionHub.Division.self <=~? CompanyDivisionRegionHub.self)
    }

    @Test
    func strictGreaterMixed_sameFamilyLens_excludesEqual() {
        #expect(CompanyDivisionRegionHub.self >~? CompanyDivisionRegionHub.Division.self)
        #expect(!(CompanyDivisionRegionHub.Division.self >~? CompanyDivisionRegionHub.Division.self))
    }

    // MARK: - Mixed operators agree with pure operators (same family, PrismTypes)

    @Test
    func mixedGreaterThanOrEqual_agreesWith_pureOperator() {
        let mixed = NetworkError.Prisms.TimeoutNode.self >=~? NetworkError.Prisms.TimeoutNode.self
        let pure = NetworkError.Prisms.TimeoutNode.self >=~ NetworkError.Prisms.TimeoutNode.self
        #expect(mixed == pure)
    }

    @Test
    func mixedTilde_agreesWith_pureOperator() {
        let mixed = NetworkError.Prisms.TimeoutNode.self ~=? NetworkError.Prisms.TimeoutNode.self
        let pure = NetworkError.Prisms.TimeoutNode.self ~= NetworkError.Prisms.TimeoutNode.self
        #expect(mixed == pure)
    }

    @Test
    func mixedClassify_agreesWith_pureClassify() {
        let mixed = classifyMixed(OrgUnit.Prisms.ContractorNode.self, OrgUnit.Prisms.InactiveNode.self)
        let pure = classify(OrgUnit.Prisms.ContractorNode.self, OrgUnit.Prisms.InactiveNode.self)
        #expect(mixed == pure)
    }
}
