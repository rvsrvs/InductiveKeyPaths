import ExampleModels
import TypeFamilies

// MARK: - DependentHop conformers for Company algebra examples

enum CompanyHops {
    struct DivisionHop: DependentHop {
        static var value: KeyPath<Company, Division> {
            \Company.division
        }
    }

    struct RegionHop: DependentHop {
        static var value: KeyPath<Division, Region> {
            \Division.region
        }
    }

    struct HubHop: DependentHop {
        static var value: KeyPath<Region, Hub> {
            \Region.hub
        }
    }

    struct DepartmentHop: DependentHop {
        static var value: KeyPath<Hub, Department> {
            \Hub.department
        }
    }
}
