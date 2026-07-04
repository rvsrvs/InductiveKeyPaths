//
//  DependentTypes.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/29/26.
//

public protocol DependentTypes<D>: ~Copyable, ~Escapable {
    associatedtype D
    static var value: D { get }
}

public extension DependentTypes {
    var value: D { Self.value }
}
