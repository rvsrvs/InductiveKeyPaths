import ExampleModels
import InductiveKeyPath
import KeyPathAlgebra
import Testing
import TypeFamilies

// MARK: - Cross-family isSuperpath test (Phase 4)

// Phase 4: verify that a shared `XxxHop` token enum makes cross-family `isSuperpath`
// work correctly via `HopSequence.isPrefixOf`. A writable key-path leaf to `.department`
// is a superpath of a read-only branch to `.department.name` because they share the same
// `DepartmentHop` token (same `PathHopID = ObjectIdentifier`) for the first hop.
//
// Token enums are defined locally here as stand-ins for what `@Lens` would generate on
// `Hub`/`Department` when those types are annotated with `@Lens`. They are zero-byte and
// produce stable `PathHopID` values via `ObjectIdentifier(XxxHop.self)`.

private enum DepartmentHop {} // shared first-hop token for Hub.department
private enum DepartmentNameHop {} // second-hop token for Department.name

/// Type alias keeps line lengths within the 120-char project limit.
private typealias DepartmentNameBranch =
    InductiveKeyPath.Branch<Hub, Department, InductiveKeyPath.Leaf<Department, String>>

@Suite("Cross-family isSuperpath via shared hop token")
struct CrossFamilyIsSuperpathTests {
    /// writable 1-hop leaf: InductiveWritableKeyPath to Hub.department
    private var departmentWritable: InductiveWritableKeyPath.Leaf<Hub, Department> {
        InductiveWritableKeyPath.Leaf(
            step: \Hub.department,
            hopID: PathHopID(DepartmentHop.self)
        )
    }

    /// read-only 2-hop branch: InductiveKeyPath to Hub.department.name
    private var departmentNameReadOnly: DepartmentNameBranch {
        InductiveKeyPath.Branch(
            step: \Hub.department,
            hopID: PathHopID(DepartmentHop.self),
            tail: InductiveKeyPath.Leaf(
                step: \Department.name,
                hopID: PathHopID(DepartmentNameHop.self)
            )
        )
    }

    /// The writable 1-hop leaf to `.department` is a superpath of the read-only 2-hop branch to
    /// `.department.name` — because the shared `DepartmentHop` token makes the first hop ID
    /// identical across families, and `StructuralProduct(departmentID, StructuralNil())` is a
    /// prefix of `StructuralProduct(departmentID, StructuralProduct(nameID, StructuralNil()))`.
    @Test
    func writableLeaf_isSuperpath_of_readOnlyBranch_sharedDepartmentHop() {
        // Cross-family prefix check via shared HopSequence components.
        let isSuper = departmentWritable.components.isPrefixOf(departmentNameReadOnly.components)
        #expect(isSuper)
    }

    /// The read-only 2-hop branch is NOT a superpath of the writable 1-hop leaf —
    /// a longer sequence is not a prefix of a shorter one.
    @Test
    func readOnlyBranch_isNotSuperpath_of_writableLeaf() {
        let isSuper = departmentNameReadOnly.components.isPrefixOf(departmentWritable.components)
        #expect(!isSuper)
    }

    /// Reflexivity: the writable leaf's components are a prefix of themselves.
    @Test
    func writableLeaf_isSuperpath_of_itself() {
        let isSuper = departmentWritable.components.isPrefixOf(departmentWritable.components)
        #expect(isSuper)
    }

    /// Reflexivity: the read-only branch's components are a prefix of themselves.
    @Test
    func readOnlyBranch_isSuperpath_of_itself() {
        let isSuper = departmentNameReadOnly.components.isPrefixOf(departmentNameReadOnly.components)
        #expect(isSuper)
    }
}
