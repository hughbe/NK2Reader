//
//  NK2FileTests.swift
//  
//
//  Created by Hugh Bellamy on 27/10/2020.
//

import DataStream
import Foundation
import MAPI
import WindowsDataTypes

/// The autocomplete list, the names and addresses that Outlook 2002 and later suggest in an address box.
///
/// Outlook 2002, 2003 and 2007 keep it in an .NK2 file, with major version 10. Outlook 2010 and later keep it in a
/// stream with major version 12, in the mailbox and in a local file named "Stream_Autocomplete_…dat". The two differ
/// only in the header and the end.
///
/// See Docs/NK2.md for the format, and
/// https://docs.microsoft.com/en-us/office/client-developer/outlook/mapi/autocomplete-stream
public struct NK2File {
    private let metadata: UInt32
    /// 10 in an .NK2 file and 12 in the stream of Outlook 2010 and later.
    public let majorVersionNumber: UInt32
    /// 0 in Outlook 2002's files and in the stream, and 1 in the files of Outlook 2003 and 2007. Outlook ignores it.
    public let minorVersionNumber: UInt32
    private let rowSet: RowSet
    private let extraInformation: [UInt8]
    /// When the list was last changed. Outlook 2002's files don't have it.
    public let lastModificationTime: Date?
    /// The bytes after the list. Outlook 2002 to 2007 write an .NK2 file over the old one from its start and don't shorten
    /// it, so bytes of a longer earlier list can follow.
    public let unusedBytes: Data
    public var rows: [Row] {
        return rowSet.rows
    }
    
    public init(data: Data) throws {
        var dataStream = DataStream(data)
        try self.init(dataStream: &dataStream)
    }
    
    public init(dataStream: inout DataStream) throws {
        /// Metadata 4
        self.metadata = try dataStream.read(endianess: .littleEndian)
        guard self.metadata == 0xBAADF00D else {
            throw NK2ReadError.invalidSignature(signature: self.metadata)
        }
        
        /// Major Version Number 4
        self.majorVersionNumber = try dataStream.read(endianess: .littleEndian)
        guard self.majorVersionNumber == 10 || self.majorVersionNumber == 12 else {
            throw NK2ReadError.unsupportedVersion(majorVersion: self.majorVersionNumber)
        }
        
        /// Minor Version Number 4
        self.minorVersionNumber = try dataStream.read(endianess: .littleEndian)

        /// Row-set Variable
        self.rowSet = try RowSet(dataStream: &dataStream, layout: .autocompleteStream)

        /// Extra information byte count EI 4
        /// Extra information EI
        /// Metadata 8
        /// Last written/modification date and time
        /// Outlook 2002 writes the count, which is 0, and no time. Its files are the ones with version 10.0.
        let hasTime = self.majorVersionNumber != 10 || self.minorVersionNumber != 0
        func readEnd() throws -> ([UInt8], Date?) {
            let extraInformationByteCount: UInt32 = try dataStream.read(endianess: .littleEndian)
            let extraInformation = try dataStream.readBytes(count: Int(extraInformationByteCount))
            return (extraInformation, hasTime ? try FILETIME(dataStream: &dataStream).date : nil)
        }

        do {
            (self.extraInformation, self.lastModificationTime) = try readEnd()
        } catch {
            /// Outlook 2002 to 2007 load an .NK2 file that ends after its rows. Outlook 2010 and later refuse such a stream.
            guard self.majorVersionNumber == 10 else {
                throw error
            }

            self.extraInformation = []
            self.lastModificationTime = nil
        }

        self.unusedBytes = Data(try dataStream.readBytes(count: dataStream.remainingCount))
    }
    
    /// The file a row set is read from.
    internal enum Layout {
        /// An autocomplete stream or .NK2 file (Outlook 2002 and later).
        case autocompleteStream
        /// An Outlook 98 or Outlook 2000 nickname file (.NICK).
        case nicknameFile
    }

    /// https://docs.microsoft.com/en-us/office/client-developer/outlook/mapi/autocomplete-stream
    /// Row-set Layout
    /// The row-set layout is as follows:
    /// The number of rows identifies how many rows come in the next part of the binary stream sequence.
    internal struct RowSet {
        public let rows: [Row]
        
        public init(dataStream: inout DataStream, layout: Layout) throws {
            /// Number of rows 4
            let numberOfRows: UInt32 = try dataStream.read(endianess: .littleEndian)
            
            var rows: [Row] = []
            for _ in 0..<numberOfRows {
                let row = try Row(dataStream: &dataStream, layout: layout)
                rows.append(row)
            }
            
            self.rows = rows
        }
    }

    /// https://docs.microsoft.com/en-us/office/client-developer/outlook/mapi/autocomplete-stream
    /// Row Layout
    /// Each row is of the following format:
    /// The number of properties identifies how many properties come in the next part of the binary stream sequence.
    /// http://portalvhds6gyn3khqwmgzd.blob.core.windows.net/files/NK2/NK2WithBinaryExample.pdf
    public struct Row: MessageStorage {
        internal let properties: [UInt16: Any?]

        /// For a row of a nickname file (.NICK), the properties that Outlook couldn't get when it added the row, by
        /// property identifier. Each is a PT_ERROR property in the file, and the value is its error code, such as
        /// MAPI_E_NOT_FOUND (0x8004010F). For a row of an .NK2 file this is empty, and PT_ERROR properties are kept
        /// with the other properties.
        public let errorCodes: [UInt16: UInt32]
        
        fileprivate init(dataStream: inout DataStream, layout: Layout) throws {
            /// Number of properties 4
            let numberOfProperties: UInt32 = try dataStream.read(endianess: .littleEndian)
            
            /// Properties Variable
            var properties: [UInt16: Any?] = [:]
            var errorCodes: [UInt16: UInt32] = [:]
            for _ in 0..<numberOfProperties {
                let property = try Property(dataStream: &dataStream, layout: layout)
                if layout == .nicknameFile && property.tag.type == .errorCode {
                    errorCodes[property.tag.id] = property.value as? UInt32
                } else if properties[property.tag.id] == nil {
                    /// Outlook keeps a repeated property, and finds the first one when it looks for it.
                    properties[property.tag.id] = .some(property.value)
                }
            }
            
            self.properties = properties
            self.errorCodes = errorCodes
        }
        
        public func getProperty<T>(id: UInt16) -> T? {
            return properties[id] as? T
        }

        public func getProperty<T>(name: NamedProperty) -> T? {
            fatalError("Named properties are not supported in NK2 files")
        }
    }
    
    /// https://docs.microsoft.com/en-us/office/client-developer/outlook/mapi/autocomplete-stream
    /// Property Layout
    /// Each property is of the following format:
    private struct Property {
        public let tag: PropertyTag
        public let value: Any?
        
        public init(dataStream: inout DataStream, layout: Layout) throws {
            /// Property Tag 4
            /// The Property Value Union and the Value Data are to be interpreted based on the property tag in the first 4 bytes of the property
            /// block. This property tag is in the same format as a MAPI property tag. Bits 0 through 15 of the property tag are the property's
            /// type. Bits 16 through 31 are the property's identifier. The property type determines how the rest of the property should be read.
            let tag = try PropertyTag(dataStream: &dataStream)
            self.tag = tag
            
            /// Reserved Data 4
            let _: UInt32 = try dataStream.read(endianess: .littleEndian)
            
            /// Property Value Union 8
            let propertyValueUnion: UInt64 = try dataStream.read(endianess: .littleEndian)
            let low = UInt32(truncatingIfNeeded: propertyValueUnion)

            func readData() throws -> [UInt8] {
                let numberOfBytes: UInt32 = try dataStream.read(endianess: .littleEndian)
                return try dataStream.readBytes(count: Int(numberOfBytes))
            }

            /// PT_STRING8: the number of bytes and the bytes, with a NULL terminator. The text ends at the first NULL.
            func readString8() throws -> String {
                let bytes = try readData().prefix { $0 != 0 }
                /// Windows-1252 leaves five bytes undefined, which make the whole conversion fail.
                return String(bytes: bytes, encoding: .windowsCP1252) ?? String(bytes: bytes, encoding: .isoLatin1)!
            }

            /// PT_UNICODE: the same with UTF-16 code units. An odd last byte isn't part of a code unit, and half of a
            /// surrogate pair becomes U+FFFD.
            func readString() throws -> String {
                let bytes = try readData()
                let units = stride(from: 0, to: bytes.count - 1, by: 2).map { UInt16(bytes[$0]) | UInt16(bytes[$0 + 1]) << 8 }
                return String(decoding: units.prefix { $0 != 0 }, as: UTF16.self)
            }

            func readValues<T>(_ read: () throws -> T) throws -> [T] {
                let numberOfValues: UInt32 = try dataStream.read(endianess: .littleEndian)
                var values: [T] = []
                for _ in 0..<numberOfValues {
                    values.append(try read())
                }

                return values
            }

            /// Dynamic Values
            /// Some properties have data in a Value Data block after the first 16 bytes that contain the Property Tag, the Reserved
            /// Data, and the Property Value Union. The union is then whatever was in memory, such as a pointer. In an .NK2 file or a
            /// stream these are PT_STRING8, PT_UNICODE, PT_CLSID, PT_BINARY, PT_MV_BINARY, PT_MV_STRING8 and PT_MV_UNICODE. Outlook
            /// 98 and Outlook 2000 write data only for PT_STRING8, PT_BINARY and PT_CLSID (see Docs/NICK.md).
            /// Static Values
            /// A property of any other type is the 16 bytes alone, with its value in the union. For the types that hold a
            /// pointer (PT_OBJECT and the other multiple-value types), the value is lost.
            switch (self.tag.type, layout) {
            case (.string8, _):
                self.value = try readString8()
            case (.guid, _):
                self.value = try GUID(dataStream: &dataStream)
            case (.binary, _):
                self.value = Data(try readData())
            case (.string, .autocompleteStream):
                self.value = try readString()
            case (.multipleBinary, .autocompleteStream):
                self.value = try readValues { Data(try readData()) }
            case (.multipleString8, .autocompleteStream):
                self.value = try readValues(readString8)
            case (.multipleString, .autocompleteStream):
                self.value = try readValues(readString)
            case (.integer16, _):
                self.value = UInt16(truncatingIfNeeded: propertyValueUnion)
            case (.integer32, _), (.errorCode, _):
                self.value = low
            case (.floating32, _):
                self.value = Float(bitPattern: low)
            case (.floating64, _):
                self.value = Double(bitPattern: propertyValueUnion)
            case (.boolean, _):
                self.value = UInt16(truncatingIfNeeded: propertyValueUnion) != 0
            case (.time, _):
                self.value = FILETIME(dwLowDateTime: low, dwHighDateTime: UInt32(propertyValueUnion >> 32)).date
            case (.null, _), (.string, _), (.objectOrEmbeddedTable, _), (.multipleInteger16, _), (.multipleInteger32, _),
                 (.multipleFloating32, _), (.multipleFloating64, _), (.multipleCurrency, _), (.multipleFloatingTime, _),
                 (.multipleInteger64, _), (.multipleString8, _), (.multipleString, _), (.multipleTime, _),
                 (.multipleGuid, _), (.multipleBinary, _):
                self.value = nil
            default:
                self.value = propertyValueUnion
            }
        }
    }
}
