//
//  InductiveKeyPath+Hashable.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/29/26.
//

extension InductiveKeyPath: Hashable {
    /// Hash is aligned with ~= (extensional equality): determined by the
    /// cut-eliminated component sequence, not the structural representation.
    /// ** Paths that differ only by identity hops hash identically. **
    public func hash(into hasher: inout Hasher) {
        for kp in componentKeyPaths {
            hasher.combine(kp)
        }
    }
}
