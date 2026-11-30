# Vendored packages

## SwiftLAME

A copy of [hidden-spectrum/SwiftLAME](https://github.com/hidden-spectrum/SwiftLAME) 0.1.0 with one change:
the `unsafeFlags` line is removed from `Package.swift`.

Xcode 27 refuses to build an app that depends on a remote package with unsafe build flags
("cannot be used as a dependency of this target because it uses unsafe build flags").
The flags only silenced compiler warnings in the LAME C sources, so removing them changes nothing in the built code.

LAME is licensed under LGPL 2.1, SwiftLAME under its own LICENSE file in this folder.
