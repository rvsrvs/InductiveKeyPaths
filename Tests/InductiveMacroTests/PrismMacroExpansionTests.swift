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

                public struct ActivePath: DependentTypes {
                    public static let value = InductiveCasePath.Leaf(casePath: \Status.Cases.active, name: "active")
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

                public struct EnabledPath: DependentTypes {
                    public static let value = InductiveCasePath.Leaf(casePath: \Flag.Cases.enabled, name: "enabled")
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

                public struct FailurePath: DependentTypes {
                    public static let value = InductiveCasePath.Leaf(casePath: \Result.Cases.failure, name: "failure")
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
    // swiftlint:disable:next function_body_length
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

                public struct CirclePath: DependentTypes {
                    public static let value = InductiveCasePath.Leaf(casePath: \Shape.Cases.circle, name: "circle")
                }

                public struct RectanglePath: DependentTypes {
                    public static let value = InductiveCasePath.Leaf(casePath: \Shape.Cases.rectangle, name: "rectangle")
                }

                public struct PointPath: DependentTypes {
                    public static let value = InductiveCasePath.Leaf(casePath: \Shape.Cases.point, name: "point")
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
