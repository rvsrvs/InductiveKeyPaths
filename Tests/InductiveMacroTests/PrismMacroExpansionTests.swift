import MacroTesting
import MacroTestUtils
import OpticsMacros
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
                    public static let active: InductiveCasePath.Leaf<Status, Int> = InductiveCasePath.Leaf(casePath: \Status.Cases.active, name: "active")
                    public struct ActiveNode: PrismTypes {
                        public typealias Root = Status
                        public typealias Predecessor = Status
                        public typealias Value = Int
                        public static var caseStep: CasePath<Status, Int> {
                            \Status.Cases.active
                        }
                        public static var components: [String] {
                            ["active"]
                        }
                    }
                }
            }

            extension Status: CasePathable {
                public struct AllCasePaths {
                    public var active: AnyCasePath<Status, Int> {
                        AnyCasePath(embed: {
                                .active($0)
                            }, extract: {
                                if case let .active(v) = $0 {
                                    return v
                                }
                                return nil
                            })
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
                    public static let enabled: InductiveCasePath.Leaf<Flag, Void> = InductiveCasePath.Leaf(casePath: \Flag.Cases.enabled, name: "enabled")
                    public struct EnabledNode: PrismTypes {
                        public typealias Root = Flag
                        public typealias Predecessor = Flag
                        public typealias Value = Void
                        public static var caseStep: CasePath<Flag, Void> {
                            \Flag.Cases.enabled
                        }
                        public static var components: [String] {
                            ["enabled"]
                        }
                    }
                }
            }

            extension Flag: CasePathable {
                public struct AllCasePaths {
                    public var enabled: AnyCasePath<Flag, Void> {
                        AnyCasePath(embed: { _ in
                                .enabled
                            }, extract: {
                                if case .enabled = $0 {
                                    return ()
                                }
                                return nil
                            })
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
                    public static let failure: InductiveCasePath.Leaf<Result, (Int, String)> = InductiveCasePath.Leaf(casePath: \Result.Cases.failure, name: "failure")
                    public struct FailureNode: PrismTypes {
                        public typealias Root = Result
                        public typealias Predecessor = Result
                        public typealias Value = (Int, String)
                        public static var caseStep: CasePath<Result, (Int, String)> {
                            \Result.Cases.failure
                        }
                        public static var components: [String] {
                            ["failure"]
                        }
                    }
                }
            }

            extension Result: CasePathable {
                public struct AllCasePaths {
                    public var failure: AnyCasePath<Result, (Int, String)> {
                        AnyCasePath(embed: {
                                .failure($0.0, $0.1)
                            }, extract: {
                                if case let .failure(a, b) = $0 {
                                    return (a, b)
                                }
                                return nil
                            })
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
                    public static let circle: InductiveCasePath.Leaf<Shape, Double> = InductiveCasePath.Leaf(casePath: \Shape.Cases.circle, name: "circle")
                    public static let rectangle: InductiveCasePath.Leaf<Shape, (Double, Double)> = InductiveCasePath.Leaf(casePath: \Shape.Cases.rectangle, name: "rectangle")
                    public static let point: InductiveCasePath.Leaf<Shape, Void> = InductiveCasePath.Leaf(casePath: \Shape.Cases.point, name: "point")
                    public struct CircleNode: PrismTypes {
                        public typealias Root = Shape
                        public typealias Predecessor = Shape
                        public typealias Value = Double
                        public static var caseStep: CasePath<Shape, Double> {
                            \Shape.Cases.circle
                        }
                        public static var components: [String] {
                            ["circle"]
                        }
                    }
                    public struct RectangleNode: PrismTypes {
                        public typealias Root = Shape
                        public typealias Predecessor = Shape
                        public typealias Value = (Double, Double)
                        public static var caseStep: CasePath<Shape, (Double, Double)> {
                            \Shape.Cases.rectangle
                        }
                        public static var components: [String] {
                            ["rectangle"]
                        }
                    }
                    public struct PointNode: PrismTypes {
                        public typealias Root = Shape
                        public typealias Predecessor = Shape
                        public typealias Value = Void
                        public static var caseStep: CasePath<Shape, Void> {
                            \Shape.Cases.point
                        }
                        public static var components: [String] {
                            ["point"]
                        }
                    }
                }
            }

            extension Shape: CasePathable {
                public struct AllCasePaths {
                    public var circle: AnyCasePath<Shape, Double> {
                        AnyCasePath(embed: {
                                .circle($0)
                            }, extract: {
                                if case let .circle(v) = $0 {
                                    return v
                                }
                                return nil
                            })
                    }
                    public var rectangle: AnyCasePath<Shape, (Double, Double)> {
                        AnyCasePath(embed: {
                                .rectangle($0.0, $0.1)
                            }, extract: {
                                if case let .rectangle(a, b) = $0 {
                                    return (a, b)
                                }
                                return nil
                            })
                    }
                    public var point: AnyCasePath<Shape, Void> {
                        AnyCasePath(embed: { _ in
                                .point
                            }, extract: {
                                if case .point = $0 {
                                    return ()
                                }
                                return nil
                            })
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
