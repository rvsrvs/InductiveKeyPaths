import Foundation
import MacroTesting
import SnapshotTesting

public enum RecordingUtilities {
    /// Controls whether `assertMacro` records new/updated expansion snapshots.
    ///
    /// Set the `MACRO_TESTING_RECORD` environment variable before running tests:
    /// - `all`     — overwrite all snapshots
    /// - `missing` — record only snapshots that don't exist yet (default)
    /// - `never`   — never record; fail if a snapshot is missing
    public static var recordMode: SnapshotTestingConfiguration.Record {
        switch ProcessInfo.processInfo
                .environment["MACRO_TESTING_RECORD"]?
                .lowercased() {
        case "all":   return .all
        case "never": return .never
        default:      return .missing
        }
    }
}
