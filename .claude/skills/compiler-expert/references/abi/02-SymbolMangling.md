# Symbol Mangling and `swift demangle`

Swift encodes type and function identities into binary symbol names through a
*mangling* scheme. Mangled names appear in crash logs, linker errors (`undefined symbol`),
and `nm` / `objdump` output. `swift demangle` decodes them.

---

## Why symbols are mangled

C exports a flat global namespace. Swift's module + type + generic parameter namespace
must be mapped to C-compatible symbol names for the linker. Mangling encodes:

- Module name
- Type nesting (outer type → inner type → ...)
- Declaration kind (function, variable, subscript, initialiser, ...)
- Generic signature (type parameters, constraints)
- Specialisation arguments (when the compiler emits a specialised copy)

---

## Reading a mangled name

Mangled Swift symbols begin with `$s` (Swift 5+). Examples:

```text
$s14InductiveKeyPath0A8KeyPathVyACyxq_Gq_xKcluig
```

Decomposed by the mangler:

```text
$s                         — Swift 5 mangling prefix
14InductiveKeyPath         — module name (length-prefixed: "InductiveKeyPath" = 14 chars)
0A8KeyPathV                — type "InductiveKeyPath" (struct = V); leading 0 = nesting reset
yACyxq_Gq_xKcluig         — subscript with generic parameters and effects
```

In practice, **use `swift demangle`** — do not decode by hand.

---

## `swift demangle`

`swift demangle` ships with the Xcode toolchain (in `xcrun swift demangle`):

```bash
# Single symbol:
xcrun swift demangle '$s14InductiveKeyPath0aB0P10appendPath9recursiveyAA0A4StepVyxq_G_tF'

# Multiple symbols from a file:
xcrun swift demangle < mangled-symbols.txt

# Inline in a crash log (replaces mangled names in a pipeline):
cat CrashReport.txt | xcrun swift demangle
```

You can also pass mangled names as positional arguments:

```bash
xcrun swift demangle \
  '$s14InductiveKeyPath0aB0P10appendPath9recursiveyAA0A4StepVyxq_G_tF' \
  '$s14InductiveKeyPath0A4StepVyxq_GV6offsetSivg'
```

---

## Common mangling components

| Component | Encoding |
|---|---|
| Module | length + name (e.g. `14InductiveKeyPath`) |
| Struct | `V` suffix |
| Class | `C` suffix |
| Enum | `O` suffix |
| Protocol | `P` suffix |
| Function / method | argument and return type encoded after the name |
| Generic type parameter | `x` (first), `q_` (second), `q0_` (third), ... |
| `throws` | `K` in the function type encoding |
| `async` | `Y` in the function type encoding |
| Subscript | `i` prefix |
| Initialiser | `c` prefix |
| Deinitialiser | `D` prefix |
| `@inlinable` thunk | additional `Ti` suffix |
| Specialised copy | `_Tg5` or similar specialisation suffix |

The mangling specification is maintained in `swiftlang/swift` →
`docs/ABI/Mangling.rst`. When in doubt, demangle rather than decode manually.

---

## Diagnosing `undefined symbol` linker errors

When the linker reports:

```text
Undefined symbols for architecture arm64:
  "_$s14InductiveKeyPath...", referenced from: ...
```

Steps:

1. Demangle the symbol: `xcrun swift demangle '$s14InductiveKeyPath...'`
2. Identify the declaration: is it a concrete function, a generic specialisation, or a
   protocol witness?
3. Check visibility: is the declaration `public`? If it is `internal`, it is not
   exported and cannot be linked from another module.
4. Check `@inlinable` / `@_alwaysEmitIntoClient`: a function marked
   `@_alwaysEmitIntoClient` has no symbol in the library binary — it is correct for
   the linker not to find it in the library; the error means the client did not inline
   it (possibly a compiler bug or incorrect attribute usage).
5. Check conditional compilation: is the declaration inside an `#if` guard that
   excludes it on the target platform?

---

## Checking library exports

After building a framework:

```bash
# List all Swift symbols exported by a library:
nm -g .build/release/libMyLibrary.dylib | grep '^\w* T ' | xcrun swift demangle

# Check whether a specific symbol is exported:
nm .build/release/libMyLibrary.dylib | grep 'InductiveKeyPath' | xcrun swift demangle
```

`T` in the `nm` output means text (code) section — the symbol has a definition.
`U` means undefined — the symbol is imported from another library.
