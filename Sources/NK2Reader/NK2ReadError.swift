//
//  NK2ReadError.swift
//  
//
//  Created by Hugh Bellamy on 27/10/2020.
//

public enum NK2ReadError: Error {
    case invalidSignature(signature: UInt32)
    /// The nickname file has no bytes. Outlook 98 can't read such a file either.
    case emptyFile
}
