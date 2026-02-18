//
//  UTType+Extensions.swift
//  Run&Read Studio
//
//  Extensions for UniformTypeIdentifiers
//

import UniformTypeIdentifiers

extension UTType {
    static var epub: UTType {
        UTType(filenameExtension: "epub") ?? .data
    }
}
