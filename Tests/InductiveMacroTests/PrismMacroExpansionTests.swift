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
    // swiftlint:disable:next function_body_length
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

                public enum ActiveHop {
                }

                public struct ActivePath: DependentTypes {
                    public static let value = InductiveCasePath.Leaf(casePath: \Status.Cases.active, hopID: PathHopID(Status.ActiveHop.self), prismWitness: AnyPrismWitness(Status._ActivePrism.self))
                }

                public enum _ActivePrism: PrismExtract {
                    public typealias Root = Status
                    public typealias Value = Int
                    public static func _prismExtract(from root: borrowing Status) -> Int? {
                        guard case .active(let v) = copy root else {
                            return nil
                        }
                        return v
                    }
                    public static func _prismEmbed(_ value: consuming Int) -> Status {
                        return .active(value)
                    }
                }
            }

            extension Status: CasePathable {
                public struct AllCasePaths {
                    public var active: CasePathAccessor<Status, Int> {
                        CasePathAccessor(embed: {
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
    // swiftlint:disable:next function_body_length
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

                public enum EnabledHop {
                }

                public struct EnabledPath: DependentTypes {
                    public static let value = InductiveCasePath.Leaf(casePath: \Flag.Cases.enabled, hopID: PathHopID(Flag.EnabledHop.self), prismWitness: AnyPrismWitness(Flag._EnabledPrism.self))
                }

                public enum _EnabledPrism: PrismExtract {
                    public typealias Root = Flag
                    public typealias Value = Void
                    public static func _prismExtract(from root: borrowing Flag) -> Void? {
                        guard case .enabled = copy root else {
                            return nil
                        }
                        return ()
                    }
                    public static func _prismEmbed(_ value: consuming Void) -> Flag {
                        return .enabled
                    }
                }
            }

            extension Flag: CasePathable {
                public struct AllCasePaths {
                    public var enabled: CasePathAccessor<Flag, Void> {
                        CasePathAccessor(embed: { _ in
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
    // swiftlint:disable:next function_body_length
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

                public enum FailureHop {
                }

                public struct FailurePath: DependentTypes {
                    public static let value = InductiveCasePath.Leaf(casePath: \Result.Cases.failure, hopID: PathHopID(Result.FailureHop.self), prismWitness: AnyPrismWitness(Result._FailurePrism.self))
                }

                public enum _FailurePrism: PrismExtract {
                    public typealias Root = Result
                    public typealias Value = (Int, String)
                    public static func _prismExtract(from root: borrowing Result) -> (Int, String)? {
                        guard case .failure(let a, let b) = copy root else {
                            return nil
                        }
                        return (a, b)
                    }
                    public static func _prismEmbed(_ value: consuming (Int, String)) -> Result {
                        return .failure(value.0, value.1)
                    }
                }
            }

            extension Result: CasePathable {
                public struct AllCasePaths {
                    public var failure: CasePathAccessor<Result, (Int, String)> {
                        CasePathAccessor(embed: {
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

                public enum CircleHop {
                }

                public struct CirclePath: DependentTypes {
                    public static let value = InductiveCasePath.Leaf(casePath: \Shape.Cases.circle, hopID: PathHopID(Shape.CircleHop.self), prismWitness: AnyPrismWitness(Shape._CirclePrism.self))
                }

                public enum _CirclePrism: PrismExtract {
                    public typealias Root = Shape
                    public typealias Value = Double
                    public static func _prismExtract(from root: borrowing Shape) -> Double? {
                        guard case .circle(let v) = copy root else {
                            return nil
                        }
                        return v
                    }
                    public static func _prismEmbed(_ value: consuming Double) -> Shape {
                        return .circle(value)
                    }
                }

                public enum RectangleHop {
                }

                public struct RectanglePath: DependentTypes {
                    public static let value = InductiveCasePath.Leaf(casePath: \Shape.Cases.rectangle, hopID: PathHopID(Shape.RectangleHop.self), prismWitness: AnyPrismWitness(Shape._RectanglePrism.self))
                }

                public enum _RectanglePrism: PrismExtract {
                    public typealias Root = Shape
                    public typealias Value = (Double, Double)
                    public static func _prismExtract(from root: borrowing Shape) -> (Double, Double)? {
                        guard case .rectangle(let a, let b) = copy root else {
                            return nil
                        }
                        return (a, b)
                    }
                    public static func _prismEmbed(_ value: consuming (Double, Double)) -> Shape {
                        return .rectangle(value.0, value.1)
                    }
                }

                public enum PointHop {
                }

                public struct PointPath: DependentTypes {
                    public static let value = InductiveCasePath.Leaf(casePath: \Shape.Cases.point, hopID: PathHopID(Shape.PointHop.self), prismWitness: AnyPrismWitness(Shape._PointPrism.self))
                }

                public enum _PointPrism: PrismExtract {
                    public typealias Root = Shape
                    public typealias Value = Void
                    public static func _prismExtract(from root: borrowing Shape) -> Void? {
                        guard case .point = copy root else {
                            return nil
                        }
                        return ()
                    }
                    public static func _prismEmbed(_ value: consuming Void) -> Shape {
                        return .point
                    }
                }
            }

            extension Shape: CasePathable {
                public struct AllCasePaths {
                    public var circle: CasePathAccessor<Shape, Double> {
                        CasePathAccessor(embed: {
                                .circle($0)
                            }, extract: {
                                if case let .circle(v) = $0 {
                                    return v
                                }
                                return nil
                            })
                    }
                    public var rectangle: CasePathAccessor<Shape, (Double, Double)> {
                        CasePathAccessor(embed: {
                                .rectangle($0.0, $0.1)
                            }, extract: {
                                if case let .rectangle(a, b) = $0 {
                                    return (a, b)
                                }
                                return nil
                            })
                    }
                    public var point: CasePathAccessor<Shape, Void> {
                        CasePathAccessor(embed: { _ in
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

// MARK: - PrismAttachedMacro P2 error-path diagnostics (bug 2533b75)

/// The P2 catch block in `PrismAttachedMacro.expansion(of:attachedTo:providingExtensionsOf:…)`
/// calls `context.diagnose(…)` and `return []` — it does NOT re-throw.
/// The bug was a comment/code mismatch: the comment said "re-throw is acceptable here" while
/// the code actually performed diagnose-and-return.
///
/// This test suite verifies the observable consequence: applying `@Prism` to a non-enum type
/// surfaces a compile-time diagnostic rather than propagating a thrown error through the
/// expansion machinery. On the unfixed code the comment was incorrect (behaviour was always
/// diagnose-and-return); on the fixed code both comment and behaviour are aligned.
@Suite(
    "PrismAttachedMacro diagnostics — non-enum attachment (bug 2533b75)",
    .macros(["Prism": PrismAttachedMacro.self], record: RecordingUtilities.recordMode)
)
struct PrismMacroDiagnosticTests {
    /// Applying @Prism to a struct must emit a diagnostic and produce an empty expansion,
    /// not re-throw — confirming the diagnose-and-return path described by the corrected
    /// P2 comment (bug 2533b75: comment/code mismatch in PrismAttachedMacro).
    @Test
    func prism_appliedToStruct_diagnoses() {
        assertMacro {
            """
            @Prism
            struct NotAnEnum {
                var value: Int
            }
            """
        } diagnostics: {
            """
            @Prism
            ┬─────
            ├─ 🛑 @Prism can only be applied to an enum
            ╰─ 🛑 @Prism can only be applied to an enum
            struct NotAnEnum {
                var value: Int
            }
            """
        }
    }
}
