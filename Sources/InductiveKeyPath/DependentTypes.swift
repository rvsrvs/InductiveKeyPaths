//
//  DependentTypes.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/29/26.
//

public protocol DependentTypes<D>: ~Copyable, ~Escapable, Sendable {
    associatedtype D: Sendable
    static var value: D { get }
}

public extension DependentTypes {
    var value: D { Self.value }
}

public protocol InductiveTypes {
    associatedtype Next
}

public extension DependentTypes where D: InductiveTypes {
    static var next: D.Next.Type { D.Next.self }
}

extension Never: InductiveTypes {
    public typealias Next = Self
}
