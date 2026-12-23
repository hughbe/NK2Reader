//
//  NK2ReadError.swift
//  
//
//  Created by Hugh Bellamy on 27/10/2020.
//

public enum NK2ReadError: Error {
    case invalidSignature(signature: UInt32)
    /// Outlook reads only major version 10 (.NK2 files) and 12 (the stream of Outlook 2010 and later).
    case unsupportedVersion(majorVersion: UInt32)
    /// The nickname file has no bytes. Outlook 98 can't read such a file either.
    case emptyFile
}
