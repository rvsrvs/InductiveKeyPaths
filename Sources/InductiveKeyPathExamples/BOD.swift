//
//  BOD.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/27/26.
//

import InductiveKeyPath

//let _ = InductiveKeyPath(\Blog.owner, \.displayName)
let exampleKeyPath = \Blog.owner.displayName

public protocol KeyPaths<
    Model,
    Value,
    Next
>: Sendable, Hashable, Equatable {
    associatedtype Model
    associatedtype Value
    associatedtype Next: KeyPaths

    var completePath: KeyPath<Model, Value> { get }
    var nextPathElement: KeyPath<Model, Next> { get }
}

extension Never: KeyPaths {
    public typealias Model = Self
    public typealias Value = Self
    public typealias Next = Self

    public var completePath: KeyPath<Never, Never> { fatalError() }
    public var nextPathElement: KeyPath<Never, Never> { fatalError() }
}

struct TotalKeyPath<Parent, Model, Value, Next: KeyPaths>: @unchecked Sendable, KeyPaths {
    let completePath: KeyPath<Model, Value>
    let nextPathElement: KeyPath<Model, Next>

    init(
        completePath: KeyPath<Model, Value>,
        nextPathElement: KeyPath<Model, Next>
    ) {
        self.completePath = completePath
        self.nextPathElement = nextPathElement
    }
}

struct BOD: @unchecked Sendable {
    typealias Root = Self
    typealias Parent = Never
    typealias Value = Self
    typealias Next = Owner
    static let keyPath = \Blog.self
    struct Owner: @unchecked Sendable {
        typealias Root = BOD
        typealias Next = DisplayName
        static let keyPath = \Blog.owner
        struct DisplayName: @unchecked Sendable {
            typealias Next = Never
            static let keyPath = \Blog.owner.displayName
        }
    }
    init<Root, Value>(_ keyPath: KeyPath<Root, Value>) {
        
    }
}

struct CutElimination {
    let emailPath: InductiveKeyPath<_, Author, _> = #inductive(\Blog.owner.profile.contact.email)
    let emailPath2: InductiveKeyPath<_, Author, _> = #inductive(\Blog.owner.self.profile.self.contact.self.email)
    let emailPath3: InductiveKeyPath<_, Blog, _> = #inductive(\Blog.self.owner.self.profile.self.contact.self.email)
    #keypath("emailPath4", \Blog.self.owner.self.profile.self.contact.self.email)
}
