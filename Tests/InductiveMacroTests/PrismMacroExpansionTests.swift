import InductiveKeyPathMacros
import MacroTesting
import MacroTestUtils
import Testing

@Suite(
    "PrismAttachedMacro expansion — single-value case",
    .macros(["Prism": PrismAttachedMacro.self], record: RecordingUtilities.recordMode)
)
struct PrismMacroSingleValueExpansionTests {
    @Test
    func singleValueCase_allLayers() {
        assertMacro {
            """
            @Prism
            enum Status {
                case active(Int)
            }
            """
        } expansion: {
            #"""
            enum Status {
                case active(Int)

                public enum Prisms {
                    public static let active: InductiveCasePath<Status, Never, Int> =
                        .leaf(\Status.Cases.active)

                    public struct ActiveNode: PrismTypes {
                        public typealias Root = Status
                        public typealias Predecessor = Status
                        public typealias Value = Int
                        public static var caseStep: CaseKeyPath<Status, Int> {
                            \Status.Cases.active
                        }
                        public static var components: [AnyKeyPath] {
                            [caseStep]
                        }
                    }
                }
            }

            extension Status: CasePathable {
                public struct AllCasePaths {
                    public var active: AnyCasePath<Status, Int> {
                        AnyCasePath(
                            embed: {
                                .active($0)
                            },
                            extract: {
                                if case let .active(v) = $0 {
                                    return v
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
            """#
        }
    }
}

@Suite(
    "PrismAttachedMacro expansion — zero-value case",
    .macros(["Prism": PrismAttachedMacro.self], record: RecordingUtilities.recordMode)
)
struct PrismMacroZeroValueExpansionTests {
    @Test
    func zeroValueCase_allLayers() {
        assertMacro {
            """
            @Prism
            enum Flag {
                case enabled
            }
            """
        } expansion: {
            #"""
            enum Flag {
                case enabled

                public enum Prisms {
                    public static let enabled: InductiveCasePath<Flag, Never, Void> =
                        .leaf(\Flag.Cases.enabled)

                    public struct EnabledNode: PrismTypes {
                        public typealias Root = Flag
                        public typealias Predecessor = Flag
                        public typealias Value = Void
                        public static var caseStep: CaseKeyPath<Flag, Void> {
                            \Flag.Cases.enabled
                        }
                        public static var components: [AnyKeyPath] {
                            [caseStep]
                        }
                    }
                }
            }

            extension Flag: CasePathable {
                public struct AllCasePaths {
                    public var enabled: AnyCasePath<Flag, Void> {
                        AnyCasePath(
                            embed: { _ in
                                .enabled
                            },
                            extract: {
                                if case .enabled = $0 {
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
            """#
        }
    }
}

@Suite(
    "PrismAttachedMacro expansion — multi-value case",
    .macros(["Prism": PrismAttachedMacro.self], record: RecordingUtilities.recordMode)
)
struct PrismMacroMultiValueExpansionTests {
    @Test
    func multiValueCase_allLayers() {
        assertMacro {
            """
            @Prism
            enum Result {
                case failure(Int, String)
            }
            """
        } expansion: {
            #"""
            enum Result {
                case failure(Int, String)

                public enum Prisms {
                    public static let failure: InductiveCasePath<Result, Never, (Int, String)> =
                        .leaf(\Result.Cases.failure)

                    public struct FailureNode: PrismTypes {
                        public typealias Root = Result
                        public typealias Predecessor = Result
                        public typealias Value = (Int, String)
                        public static var caseStep: CaseKeyPath<Result, (Int, String)> {
                            \Result.Cases.failure
                        }
                        public static var components: [AnyKeyPath] {
                            [caseStep]
                        }
                    }
                }
            }

            extension Result: CasePathable {
                public struct AllCasePaths {
                    public var failure: AnyCasePath<Result, (Int, String)> {
                        AnyCasePath(
                            embed: {
                                .failure($0.0, $0.1)
                            },
                            extract: {
                                if case let .failure(a, b) = $0 {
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
            """#
        }
    }
}

@Suite(
    "PrismAttachedMacro expansion — mixed case shapes",
    .macros(["Prism": PrismAttachedMacro.self], record: RecordingUtilities.recordMode)
)
struct PrismMacroMixedShapeExpansionTests {
    @Test
    func allThreeCaseShapes() {
        assertMacro {
            """
            @Prism
            enum Shape {
                case circle(Double)
                case rectangle(Double, Double)
                case point
            }
            """
        } expansion: {
            #"""
            enum Shape {
                case circle(Double)
                case rectangle(Double, Double)
                case point

                public enum Prisms {
                    public static let circle: InductiveCasePath<Shape, Never, Double> =
                        .leaf(\Shape.Cases.circle)
                    public static let rectangle: InductiveCasePath<Shape, Never, (Double, Double)> =
                        .leaf(\Shape.Cases.rectangle)
                    public static let point: InductiveCasePath<Shape, Never, Void> =
                        .leaf(\Shape.Cases.point)

                    public struct CircleNode: PrismTypes {
                        public typealias Root = Shape
                        public typealias Predecessor = Shape
                        public typealias Value = Double
                        public static var caseStep: CaseKeyPath<Shape, Double> {
                            \Shape.Cases.circle
                        }
                        public static var components: [AnyKeyPath] {
                            [caseStep]
                        }
                    }
                    public struct RectangleNode: PrismTypes {
                        public typealias Root = Shape
                        public typealias Predecessor = Shape
                        public typealias Value = (Double, Double)
                        public static var caseStep: CaseKeyPath<Shape, (Double, Double)> {
                            \Shape.Cases.rectangle
                        }
                        public static var components: [AnyKeyPath] {
                            [caseStep]
                        }
                    }
                    public struct PointNode: PrismTypes {
                        public typealias Root = Shape
                        public typealias Predecessor = Shape
                        public typealias Value = Void
                        public static var caseStep: CaseKeyPath<Shape, Void> {
                            \Shape.Cases.point
                        }
                        public static var components: [AnyKeyPath] {
                            [caseStep]
                        }
                    }
                }
            }

            extension Shape: CasePathable {
                public struct AllCasePaths {
                    public var circle: AnyCasePath<Shape, Double> {
                        AnyCasePath(
                            embed: {
                                .circle($0)
                            },
                            extract: {
                                if case let .circle(v) = $0 {
                                    return v
                                }
                                return nil
                            }
                        )
                    }
                    public var rectangle: AnyCasePath<Shape, (Double, Double)> {
                        AnyCasePath(
                            embed: {
                                .rectangle($0.0, $0.1)
                            },
                            extract: {
                                if case let .rectangle(a, b) = $0 {
                                    return (a, b)
                                }
                                return nil
                            }
                        )
                    }
                    public var point: AnyCasePath<Shape, Void> {
                        AnyCasePath(
                            embed: { _ in
                                .point
                            },
                            extract: {
                                if case .point = $0 {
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
            """#
        }
    }
}
