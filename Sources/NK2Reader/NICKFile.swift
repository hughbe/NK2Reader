//
//  NICKFile.swift
//
//
//  Created by Hugh Bellamy on 19/12/2026.
//

import DataStream
import Foundation

/// A nickname file (.NICK), where Outlook 98 and Outlook 2000 keep the nickname cache: the names typed in an
/// address box that the user resolved by choosing an address. Outlook 2002 and Outlook 2003 read it when there is no
/// .NK2 file, and write the cache to an .NK2 file.
///
/// The file is a row set with no header or footer. Its rows and properties have the layout of the row set in an .NK2
/// file, except that only PT_STRING8, PT_BINARY and PT_CLSID values have data after the 16-byte property. Each row's
/// first property is the nickname, the text that was typed, as `PR_NICK_NAME` (`0x6001001E`). The other properties
/// are those of the chosen address. The most recently used row comes first.
///
/// Outlook writes the file over the old one from its start and doesn't shorten it, so bytes of a longer earlier cache
/// can follow the row set. They are kept in `unusedBytes`.
///
/// See Docs/NICK.md for the format, where Outlook keeps the file, and the registry values that control it.
public struct NICKFile {
    public let rows: [NK2File.Row]
    public let unusedBytes: Data

    public init(data: Data) throws {
        var dataStream = DataStream(data)
        try self.init(dataStream: &dataStream)
    }

    public init(dataStream: inout DataStream) throws {
        guard dataStream.remainingCount > 0 else {
            throw NK2ReadError.emptyFile
        }

        let rowSet = try NK2File.RowSet(dataStream: &dataStream, layout: .nicknameFile)
        self.rows = rowSet.rows
        self.unusedBytes = Data(try dataStream.readBytes(count: dataStream.remainingCount))
    }
}
