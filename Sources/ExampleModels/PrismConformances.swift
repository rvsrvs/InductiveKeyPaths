import Foundation
import KeyPathAlgebra

// MARK: - NetworkError: CasePathable

extension NetworkError: CasePathable {
    public struct AllCasePaths {
        public var timeout: AnyCasePath<NetworkError, Duration> {
            AnyCasePath(
                embed: { .timeout($0) },
                extract: {
                    if case let .timeout(v) = $0 {
                        return v
                    }
                    return nil
                }
            )
        }

        public var notFound: AnyCasePath<NetworkError, URL> {
            AnyCasePath(
                embed: { .notFound($0) },
                extract: {
                    if case let .notFound(v) = $0 {
                        return v
                    }
                    return nil
                }
            )
        }

        /// Multi-value case: associated value is a tuple (Int, String).
        public var serverError: AnyCasePath<NetworkError, (Int, String)> {
            AnyCasePath(
                embed: { .serverError($0.0, $0.1) },
                extract: {
                    if case let .serverError(a, b) = $0 {
                        return (a, b)
                    }
                    return nil
                }
            )
        }
    }

    public static var allCasePaths: AllCasePaths {
        .init()
    }
}

// MARK: - NetworkError PrismTypes nodes

public struct NetworkErrorTimeout: PrismTypes {
    public typealias Root = NetworkError
    public typealias Value = Duration
    public typealias Predecessor = NetworkError
    public static var caseStep: CaseKeyPath<NetworkError, Duration> {
        \NetworkError.Cases.timeout
    }

    public static var components: [AnyKeyPath] {
        [caseStep]
    }
}

public struct NetworkErrorNotFound: PrismTypes {
    public typealias Root = NetworkError
    public typealias Value = URL
    public typealias Predecessor = NetworkError
    public static var caseStep: CaseKeyPath<NetworkError, URL> {
        \NetworkError.Cases.notFound
    }

    public static var components: [AnyKeyPath] {
        [caseStep]
    }
}

public struct NetworkErrorServerError: PrismTypes {
    public typealias Root = NetworkError
    public typealias Value = (Int, String)
    public typealias Predecessor = NetworkError
    public static var caseStep: CaseKeyPath<NetworkError, (Int, String)> {
        \NetworkError.Cases.serverError
    }

    public static var components: [AnyKeyPath] {
        [caseStep]
    }
}

// MARK: - OrgUnit: CasePathable

extension OrgUnit: CasePathable {
    public struct AllCasePaths {
        public var division: AnyCasePath<OrgUnit, Division> {
            AnyCasePath(
                embed: { .division($0) },
                extract: {
                    if case let .division(v) = $0 {
                        return v
                    }
                    return nil
                }
            )
        }

        public var contractor: AnyCasePath<OrgUnit, String> {
            AnyCasePath(
                embed: { .contractor($0) },
                extract: {
                    if case let .contractor(v) = $0 {
                        return v
                    }
                    return nil
                }
            )
        }

        /// Zero-value case: embed ignores the Void argument; extract returns () when the case matches.
        public var inactive: AnyCasePath<OrgUnit, Void> {
            AnyCasePath(
                embed: { _ in .inactive },
                extract: {
                    if case .inactive = $0 {
                        return ()
                    }
                    return nil
                }
            )
        }
    }

    public static var allCasePaths: AllCasePaths {
        .init()
    }
}

// MARK: - OrgUnit PrismTypes nodes

public struct OrgUnitDivision: PrismTypes {
    public typealias Root = OrgUnit
    public typealias Value = Division
    public typealias Predecessor = OrgUnit
    public static var caseStep: CaseKeyPath<OrgUnit, Division> {
        \OrgUnit.Cases.division
    }

    public static var components: [AnyKeyPath] {
        [caseStep]
    }
}

public struct OrgUnitContractor: PrismTypes {
    public typealias Root = OrgUnit
    public typealias Value = String
    public typealias Predecessor = OrgUnit
    public static var caseStep: CaseKeyPath<OrgUnit, String> {
        \OrgUnit.Cases.contractor
    }

    public static var components: [AnyKeyPath] {
        [caseStep]
    }
}

public struct OrgUnitInactive: PrismTypes {
    public typealias Root = OrgUnit
    public typealias Value = Void
    public typealias Predecessor = OrgUnit
    public static var caseStep: CaseKeyPath<OrgUnit, Void> {
        \OrgUnit.Cases.inactive
    }

    public static var components: [AnyKeyPath] {
        [caseStep]
    }
}

// MARK: - OrgUnit.Prisms

public extension OrgUnit {
    enum Prisms {
        /// Layer 2 — InductiveCasePath statics
        public static let division: InductiveCasePath<OrgUnit, Never, Division> =
            .leaf(\OrgUnit.Cases.division)
        public static let contractor: InductiveCasePath<OrgUnit, Never, String> =
            .leaf(\OrgUnit.Cases.contractor)
        public static let inactive: InductiveCasePath<OrgUnit, Never, Void> =
            .leaf(\OrgUnit.Cases.inactive)

        /// Layer 3 — PrismTypes node structs
        /// Named {PascalCase(caseName)}Node to avoid conflict with associated value types
        /// (e.g., struct Division inside OrgUnit.Prisms would shadow standalone Division type)
        public struct DivisionNode: PrismTypes {
            public typealias Root = OrgUnit
            public typealias Predecessor = OrgUnit
            public typealias Value = Division
            public static var caseStep: CaseKeyPath<OrgUnit, Division> {
                \OrgUnit.Cases.division
            }

            public static var components: [AnyKeyPath] {
                [caseStep]
            }
        }

        public struct ContractorNode: PrismTypes {
            public typealias Root = OrgUnit
            public typealias Predecessor = OrgUnit
            public typealias Value = String
            public static var caseStep: CaseKeyPath<OrgUnit, String> {
                \OrgUnit.Cases.contractor
            }

            public static var components: [AnyKeyPath] {
                [caseStep]
            }
        }

        public struct InactiveNode: PrismTypes {
            public typealias Root = OrgUnit
            public typealias Predecessor = OrgUnit
            public typealias Value = Void
            public static var caseStep: CaseKeyPath<OrgUnit, Void> {
                \OrgUnit.Cases.inactive
            }

            public static var components: [AnyKeyPath] {
                [caseStep]
            }
        }
    }
}

// MARK: - NetworkError.Prisms

public extension NetworkError {
    enum Prisms {
        /// Layer 2 — InductiveCasePath statics
        public static let timeout: InductiveCasePath<NetworkError, Never, Duration> =
            .leaf(\NetworkError.Cases.timeout)
        public static let notFound: InductiveCasePath<NetworkError, Never, URL> =
            .leaf(\NetworkError.Cases.notFound)
        public static let serverError: InductiveCasePath<NetworkError, Never, (Int, String)> =
            .leaf(\NetworkError.Cases.serverError)

        /// Layer 3 — PrismTypes node structs
        public struct TimeoutNode: PrismTypes {
            public typealias Root = NetworkError
            public typealias Predecessor = NetworkError
            public typealias Value = Duration
            public static var caseStep: CaseKeyPath<NetworkError, Duration> {
                \NetworkError.Cases.timeout
            }

            public static var components: [AnyKeyPath] {
                [caseStep]
            }
        }

        public struct NotFoundNode: PrismTypes {
            public typealias Root = NetworkError
            public typealias Predecessor = NetworkError
            public typealias Value = URL
            public static var caseStep: CaseKeyPath<NetworkError, URL> {
                \NetworkError.Cases.notFound
            }

            public static var components: [AnyKeyPath] {
                [caseStep]
            }
        }

        public struct ServerErrorNode: PrismTypes {
            public typealias Root = NetworkError
            public typealias Predecessor = NetworkError
            public typealias Value = (Int, String)
            public static var caseStep: CaseKeyPath<NetworkError, (Int, String)> {
                \NetworkError.Cases.serverError
            }

            public static var components: [AnyKeyPath] {
                [caseStep]
            }
        }
    }
}
