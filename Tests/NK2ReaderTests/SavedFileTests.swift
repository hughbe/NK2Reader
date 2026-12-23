import XCTest
import MAPI
import WindowsDataTypes
@testable import NK2Reader

/// Lists that each version of Outlook saved (see Resources/saved/SAVED.md), and lists built here with the damage and
/// the property types that the versions were run on. Docs/NK2.md and Docs/OutlookBugs.md describe what Outlook did.
final class SavedFileTests: XCTestCase {
    private static let time = FILETIME(dwLowDateTime: 0xA0B4C000, dwHighDateTime: 0x01DC73E5).date

    private func assertAlice(_ row: NK2File.Row, line: UInt = #line) {
        XCTAssertEqual("alice", row.nickName, line: line)
        XCTAssertEqual("Alice Smith", row.displayName, line: line)
        XCTAssertEqual("SMTP", row.addressType, line: line)
        XCTAssertEqual("asmith@example.com", row.emailAddress, line: line)
        XCTAssertEqual("asmith@example.com", row.smtpAddress, line: line)
        XCTAssertEqual("Alice Smith <asmith@example.com>", row.dropDownDisplayName, line: line)
        XCTAssertEqual(.mailUser, row.objectType, line: line)
        XCTAssertEqual(false, row.sendRichInfo, line: line)
        XCTAssertEqual(Data("SMTP:ASMITH@EXAMPLE.COM\0".utf8), row.searchKey, line: line)
        XCTAssertEqual(0xA000, row.nickNameWeight, line: line)
    }

    func testSavedByEachVersion() throws {
        for version in ["2002", "2003", "2007", "2010", "2013", "2016", "2019", "2021", "2024", "365"] {
            let isFile = ["2002", "2003", "2007"].contains(version)
            let file = try NK2File(data: getData(name: "outlook\(version)_saved", fileExtension: isFile ? "NK2" : "dat"))
            XCTAssertEqual(isFile ? 10 : 12, file.majorVersionNumber, version)
            XCTAssertEqual(version == "2003" || version == "2007" ? 1 : 0, file.minorVersionNumber, version)
            XCTAssertEqual(version == "2002" ? nil : SavedFileTests.time, file.lastModificationTime, version)
            XCTAssertTrue(file.unusedBytes.isEmpty, version)
            XCTAssertEqual(2, file.rows.count, version)
            assertAlice(file.rows[0])

            let bob = file.rows[1]
            XCTAssertEqual("bjones@example.com", bob.emailAddress, version)
            /// Outlook 2002 and later turn a PT_STRING8 value into PT_UNICODE when they load the list.
            XCTAssertEqual("René", bob.getProperty(id: 0x3A06), version)
            XCTAssertEqual(GUID(0x03020100, 0x0504, 0x0706, 0x0809, 0x0A0B0C0D0E0F), bob.getProperty(id: 0x6602), version)
            XCTAssertEqual([Data("ab".utf8), Data("c".utf8)], bob.getProperty(id: 0x0E02), version)
            XCTAssertEqual(0x1122334455667788 as UInt64, bob.getProperty(id: 0x6603), version)
            XCTAssertEqual(0x8004010F as UInt32, bob.getProperty(id: 0x3A71), version)
            XCTAssertEqual(SavedFileTests.time, bob.getProperty(id: 0x3007), version)
            /// A list of numbers has no data in the file, and doesn't move the properties after it.
            XCTAssertNil(bob.getProperty(id: 0x6601) as [UInt32]?, version)
            if version != "2002" && version != "2003" {
                XCTAssertEqual(["one", "two"], bob.getProperty(id: 0x6604), version)
                XCTAssertEqual(["three", "four"], bob.getProperty(id: 0x6605), version)
            }
            XCTAssertEqual(1252 as UInt32, bob.getProperty(id: 0x3FDE), version)
        }
    }

    /// The first row alone, saved over the two-row file.
    func testShorterListLeavesUnusedBytes() throws {
        for version in ["2002", "2003", "2007"] {
            let longer = try getData(name: "outlook\(version)_saved", fileExtension: "NK2")
            let data = try getData(name: "outlook\(version)_shorter", fileExtension: "NK2")
            let file = try NK2File(data: data)
            XCTAssertEqual(longer.count, data.count, version)
            XCTAssertEqual(1, file.rows.count, version)
            assertAlice(file.rows[0])
            XCTAssertEqual(version == "2002" ? nil : SavedFileTests.time, file.lastModificationTime, version)
            XCTAssertFalse(file.unusedBytes.isEmpty, version)
            XCTAssertEqual(longer.suffix(file.unusedBytes.count), file.unusedBytes, version)
        }
    }

    /// Outlook 98's files, loaded and saved by Outlook 2000.
    func testSavedByOutlook2000() throws {
        let three = try NICKFile(data: getData(name: "outlook2000_order1", fileExtension: "nick"))
        XCTAssertEqual(["Carol", "Bob", "Alice"], three.rows.map { $0.nickName })
        XCTAssertTrue(three.unusedBytes.isEmpty)

        let one = try NICKFile(data: getData(name: "outlook2000_maxload", fileExtension: "nick"))
        XCTAssertEqual(["Carol"], one.rows.map { $0.nickName })
        XCTAssertEqual(728, one.unusedBytes.count)
    }

    // MARK: Lists built here

    private static func bytes(_ values: UInt32...) -> [UInt8] {
        return values.flatMap { value in (0..<4).map { UInt8(truncatingIfNeeded: value >> (8 * $0)) } }
    }

    private static func property(_ tag: UInt32, union: [UInt32] = [0, 0], data: [UInt8]? = nil) -> [UInt8] {
        return bytes(tag, 0, union[0], union[1]) + (data.map { bytes(UInt32($0.count)) + $0 } ?? [])
    }

    private static let nickName = property(0x6001001F, data: Array("a\0b\0\0\0".utf8))

    /// A list of one row, with the nickname "ab" and `properties` after it.
    private static func list(_ properties: [UInt8]..., version: [UInt32] = [12, 0], rows: UInt32 = 1,
                             end: [UInt8]? = nil) -> Data {
        return Data(bytes(0xBAADF00D, version[0], version[1], rows, UInt32(properties.count + 1)) + nickName
            + properties.flatMap { $0 } + (end ?? bytes(0, 0xA0B4C000, 0x01DC73E5)))
    }

    /// Outlook writes and reads data after the property for seven types only. Any other type is 16 bytes.
    func testTypesWithoutData() throws {
        let types: [UInt32] = [0x0000, 0x0001, 0x0002, 0x0003, 0x0004, 0x0005, 0x0006, 0x0007, 0x000A, 0x000B, 0x000D, 0x0014,
                               0x0040, 0x00FB, 0x00FD, 0x00FE, 0x1002, 0x1003, 0x1004, 0x1005, 0x1006, 0x1007, 0x1014, 0x1040,
                               0x1048, 0x9999]
        for type in types {
            let data = SavedFileTests.list(SavedFileTests.property(0x66010000 | type, union: [1, 2]),
                                           SavedFileTests.property(0x60040003, union: [7, 0]))
            let file = try NK2File(data: data)
            XCTAssertEqual(7, file.rows[0].nickNameWeight, "\(type)")
            XCTAssertEqual(SavedFileTests.time, file.lastModificationTime, "\(type)")
        }
    }

    func testStrings() throws {
        func string(_ type: UInt32, _ data: [UInt8]) throws -> String? {
            let list = SavedFileTests.list(SavedFileTests.property(0x30010000 | type, data: data))
            return try NK2File(data: list).rows[0].displayName
        }

        XCTAssertEqual("Bob", try string(0x1E, Array("Bob\0".utf8)))
        XCTAssertEqual("Bob", try string(0x1E, Array("Bob".utf8)))
        XCTAssertEqual("Bo", try string(0x1E, Array("Bo\0b\0".utf8)))
        XCTAssertEqual("", try string(0x1E, []))
        XCTAssertEqual("René", try string(0x1E, [0x52, 0x65, 0x6E, 0xE9, 0]))
        XCTAssertEqual("", try string(0x1F, []))
        XCTAssertEqual("", try string(0x1F, [0, 0]))
        XCTAssertEqual("B", try string(0x1F, [0x42, 0]))
        XCTAssertEqual("B", try string(0x1F, [0x42, 0, 0x43]))
        XCTAssertEqual("\u{FFFD}a", try string(0x1F, [0x3D, 0xD8, 0x61, 0, 0, 0]))
    }

    func testRepeatedPropertyKeepsTheFirst() throws {
        let file = try NK2File(data: SavedFileTests.list(SavedFileTests.property(0x60040003, union: [7, 0]),
                                                         SavedFileTests.property(0x60040003, union: [8, 0])))
        XCTAssertEqual(7, file.rows[0].nickNameWeight)
    }

    func testVersions() throws {
        for version: UInt32 in [0, 9, 11, 13] {
            XCTAssertThrowsError(try NK2File(data: SavedFileTests.list(version: [version, 0]))) { error in
                guard case NK2ReadError.unsupportedVersion(majorVersion: version) = error else {
                    return XCTFail("\(error)")
                }
            }
        }

        for minorVersion: UInt32 in [1, 2, 5] {
            let file = try NK2File(data: SavedFileTests.list(version: [10, minorVersion]))
            XCTAssertEqual(SavedFileTests.time, file.lastModificationTime)
        }
    }

    /// Outlook 2002 to 2007 load an .NK2 file with no end, and Outlook 2010 and later refuse a stream with none.
    func testMissingEnd() throws {
        for end in [[], [0, 0], SavedFileTests.bytes(0), SavedFileTests.bytes(0, 1), SavedFileTests.bytes(1000, 0, 0)] {
            let file = try NK2File(data: SavedFileTests.list(version: [10, 1], end: end))
            XCTAssertEqual("ab", file.rows[0].nickName)
            XCTAssertNil(file.lastModificationTime)
            XCTAssertThrowsError(try NK2File(data: SavedFileTests.list(end: end)))
        }
    }

    func testCountsLargerThanTheFile() throws {
        for count: UInt32 in [3, 0x10000001, 0x15555556, 0x7FFFFFFF, 0xFFFFFFFF] {
            XCTAssertThrowsError(try NK2File(data: SavedFileTests.list(rows: count)))

            var data = SavedFileTests.list()
            data.replaceSubrange(16..<20, with: SavedFileTests.bytes(count))
            XCTAssertThrowsError(try NK2File(data: data))

            data = SavedFileTests.list()
            data.replaceSubrange(36..<40, with: SavedFileTests.bytes(count | 0x10000000))
            XCTAssertThrowsError(try NK2File(data: data))
        }
    }

    func testTruncated() throws {
        let data = SavedFileTests.list()
        for count in 0..<data.count {
            XCTAssertThrowsError(try NK2File(data: data.prefix(count)), "\(count)")
        }
    }

    /// Samples with one byte changed, to see that nothing ends the process.
    func testDamagedBytes() throws {
        for (name, fileExtension) in [("outlook2003_saved", "NK2"), ("outlook365_saved", "dat"), ("outlook2000_order1", "nick")] {
            let original = try getData(name: name, fileExtension: fileExtension)
            for index in stride(from: 0, to: original.count, by: 7) {
                for value: UInt8 in [0xFF, original[index] ^ 0x01] {
                    var data = original
                    data[index] = value
                    if fileExtension == "nick" {
                        _ = try? NICKFile(data: data)
                    } else {
                        _ = try? NK2File(data: data)
                    }
                }
            }
        }
    }

    static var allTests = [
        ("testSavedByEachVersion", testSavedByEachVersion),
        ("testShorterListLeavesUnusedBytes", testShorterListLeavesUnusedBytes),
        ("testSavedByOutlook2000", testSavedByOutlook2000),
        ("testTypesWithoutData", testTypesWithoutData),
        ("testStrings", testStrings),
        ("testRepeatedPropertyKeepsTheFirst", testRepeatedPropertyKeepsTheFirst),
        ("testVersions", testVersions),
        ("testMissingEnd", testMissingEnd),
        ("testCountsLargerThanTheFile", testCountsLargerThanTheFile),
        ("testTruncated", testTruncated),
        ("testDamagedBytes", testDamagedBytes),
    ]
}
