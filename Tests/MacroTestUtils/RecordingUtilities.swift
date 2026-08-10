import Foundation
import MacroTesting
import SnapshotTesting

public enum RecordingUtilities {
    /// Controls whether `assertMacro` records new/updated expansion snapshots.
    ///
    /// Set the `MACRO_TESTING_RECORD` environment variable before running tests:
    /// - `all`     — overwrite all snapshots
    /// - `missing` — record only snapshots that don't exist yet
    /// - `never`   — never record; fail if a snapshot is missing (default)
    ///
    /// The default (`never`) is the CI-safe choice: an absent or unrecognised
    /// value treats missing snapshots as test failures rather than silently
    /// recording new ones.
    public static var recordMode: SnapshotTestingConfiguration.Record {
        switch ProcessInfo.processInfo
            .environment["MACRO_TESTING_RECORD"]?
            .lowercased()
        {
            case "all": .all
            case "missing": .missing
            default: .never
        }
    }
}
