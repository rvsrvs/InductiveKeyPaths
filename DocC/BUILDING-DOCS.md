# Building Documentation for InductiveKeyPath

## Overview

Documentation is built using Swift-DocC via the `swift-docc-plugin`. There are
two ways to generate it:

1. **Command line** — full catalog including landing page and articles
2. **Xcode** — API reference plus landing page and articles

## Catalog Location

The DocC catalog lives at `Sources/InductiveKeyPath/InductiveKeyPath.docc/`,
inside the target source directory. Both `swift package generate-documentation`
and Xcode's **Product → Build Documentation** (Ctrl+Cmd+D) discover it
automatically — no extra flags needed.

## Method 1: Command Line (Full Docs)

Requires the `swift-docc-plugin` dependency, which is declared in `Package.swift`.

### Preview locally

    swift package \
      --disable-sandbox \
      preview-documentation \
      --target InductiveKeyPath

Then open the URL printed in the terminal (typically
`http://localhost:8080/documentation/inductivekeypath`).

### Generate a static archive

    swift package \
      --allow-writing-to-directory ./docs \
      generate-documentation \
      --target InductiveKeyPath \
      --output-path ./docs \
      --transform-for-static-hosting \
      --hosting-base-path InductiveKeyPath

This writes a deployable static site to `./docs/`.

### Document the macro plugin target

    swift package \
      --disable-sandbox \
      preview-documentation \
      --target InductiveKeyPathMacros

The macro target has no catalog; DocC generates API reference from inline
doc comments only.

## Method 2: Xcode (API Reference + Articles)

1. Open the package in Xcode: `open Package.swift`
2. Select **Product → Build Documentation** (Ctrl+Cmd+D)

Xcode compiles documentation for all targets in the scheme and opens the
result in the Documentation Viewer. The landing page and articles from
`Sources/InductiveKeyPath/InductiveKeyPath.docc/` are included.

## Directory Structure

    InductiveKeyPath/
    +-- DocC/
    |   +-- BUILDING-DOCS.md                  # this file
    +-- Sources/
    |   +-- InductiveKeyPath/
    |       +-- InductiveKeyPath.docc/         # catalog: landing page + articles
    |           +-- Info.plist                 # bundle metadata
    |           +-- InductiveKeyPath.md        # landing page
    |           +-- Articles/                  # add .md articles here
    |       +-- *.swift                        # inline comments -> API reference
    +-- Package.swift                          # includes swift-docc-plugin

## Adding Articles

1. Create a Markdown file in `Sources/InductiveKeyPath/InductiveKeyPath.docc/Articles/`.
2. Add a top-level heading and content using DocC directives.
3. Link it from the landing page (`InductiveKeyPath.md`):

       ### Essentials
       - <doc:GettingStarted>

4. Preview with the command-line method above.

## Adding API Documentation

Add DocC-flavoured doc comments in the Swift source:

    /// A brief description of the type.
    ///
    /// Extended discussion here.
    ///
    /// ## Topics
    /// ### Operations
    /// - ``someMethod()``
    ///
    /// ## See Also
    /// - <doc:GettingStarted>
    public struct MyType { ... }

Symbol links use double backticks: ``SymbolName``.
Article links use angle-bracket doc syntax: <doc:ArticleName>.

## Troubleshooting

**Plugin not found after adding to Package.swift**
Run File → Packages → Resolve Package Versions in Xcode, or:

    swift package resolve

**"found 1 file(s) which are unhandled" warning**
SPM emits this warning for `.docc` directories; the swift-docc-plugin still
processes them correctly. The warning is harmless.

**Symbol links show "not found"**
Verify the symbol is `public` and the double-backtick name matches exactly,
including argument labels (e.g. ``keypath(_:_:)``).
