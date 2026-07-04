//
//  InductiveTypes.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/3/26.
//

public protocol InductiveTypes: ~Copyable, ~Escapable {
    /// The `Value` type of the immediately following (child) node. `Never` signals a leaf.
    associatedtype Next
}

extension Never: InductiveTypes {
    public typealias Next = Self
}
