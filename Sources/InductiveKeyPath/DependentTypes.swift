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
