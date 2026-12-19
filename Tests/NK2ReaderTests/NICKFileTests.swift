import XCTest
import MAPI
import WindowsDataTypes
@testable import NK2Reader

/// The nickname files Outlook 98 wrote in the runs Resources/outlook98/MANIFEST.md describes.
final class NICKFileTests: XCTestCase {
    private static let contactsProvider = GUID(0x0AAA42FE, 0xC718, 0x101A, 0xE885, 0x0B651C240000)
    private static let mapiNotFound: UInt32 = 0x8004010F

    private func file(_ name: String) throws -> NICKFile {
        return try NICKFile(data: try getData(name: "outlook98_\(name)", fileExtension: "nick"))
    }

    /// Every property Outlook 98 writes for an Outlook Address Book entry chosen for a nickname.
    private func assertRow(_ row: NK2File.Row, nickname: String, name: String, address: String,
                           file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(nickname, row.nickName, file: file, line: line)
        XCTAssertEqual("\(name) (E-mail)", row.displayName, file: file, line: line)
        XCTAssertEqual("SMTP", row.addressType, file: file, line: line)
        XCTAssertEqual(address, row.emailAddress, file: file, line: line)
        XCTAssertEqual("\(name) (E-mail)", row.transmittableDisplayName, file: file, line: line)
        XCTAssertEqual(.mailUser, row.objectType, file: file, line: line)
        XCTAssertEqual(.mailUser, row.displayType, file: file, line: line)
        XCTAssertEqual(Data(("SMTP:" + address.uppercased()).utf8) + Data([0]), row.searchKey, file: file, line: line)
        XCTAssertEqual(true, row.sendRichInfo, file: file, line: line)
        XCTAssertNil(row.sendInternetEncoding, file: file, line: line)
        XCTAssertEqual([0x3A71: NICKFileTests.mapiNotFound], row.errorCodes, file: file, line: line)

        let entryId = row.entryId as? ContactAddressEntryID
        XCTAssertNotNil(entryId, file: file, line: line)
        XCTAssertEqual(0x00000000, entryId?.flags, file: file, line: line)
        XCTAssertEqual(NICKFileTests.contactsProvider, entryId?.providerUid, file: file, line: line)
        XCTAssertEqual(0x00000003, entryId?.version, file: file, line: line)
        XCTAssertEqual(0x00000004, entryId?.type, file: file, line: line)
        XCTAssertEqual(0x00000000, entryId?.index, file: file, line: line)
        XCTAssertEqual(0x00000018, entryId?.entryIdCount, file: file, line: line)
    }

    private func nicknames(_ file: NICKFile) -> [String?] {
        return file.rows.map { $0.nickName }
    }

    func testOne() throws {
        let file = try self.file("one")
        XCTAssertEqual(1, file.rows.count)
        assertRow(file.rows[0], nickname: "Alice", name: "Alice Smith", address: "asmith@example.com")
        XCTAssertEqual(11, file.rows[0].properties.count + file.rows[0].errorCodes.count)
        XCTAssertTrue(file.unusedBytes.isEmpty)
    }

    func testMostRecentFirst() throws {
        let file = try self.file("order1")
        XCTAssertEqual(["Carol", "Bob", "Alice"], nicknames(file))
        assertRow(file.rows[0], nickname: "Carol", name: "Carol White", address: "cwhite@example.com")
        assertRow(file.rows[1], nickname: "Bob", name: "Bob Jones", address: "bjones@example.com")
        assertRow(file.rows[2], nickname: "Alice", name: "Alice Smith", address: "asmith@example.com")
        XCTAssertTrue(file.unusedBytes.isEmpty)
    }

    func testLookupMovesToFront() throws {
        /// "alice" typed in a later session: the row for "Alice" is found ignoring case and moved to the front, and its
        /// nickname keeps the case it was added with.
        let file = try self.file("order2")
        XCTAssertEqual(["Alice", "Carol", "Bob"], nicknames(file))
        assertRow(file.rows[0], nickname: "Alice", name: "Alice Smith", address: "asmith@example.com")
        XCTAssertTrue(file.unusedBytes.isEmpty)
    }

    func testChoosingAgainReplacesTheRow() throws {
        let before = try self.file("rechoose1")
        XCTAssertEqual(["Bob", "Alice"], nicknames(before))
        assertRow(before.rows[1], nickname: "Alice", name: "Alice Smith", address: "asmith@example.com")

        let after = try self.file("rechoose2")
        XCTAssertEqual(["Alice", "Bob"], nicknames(after))
        assertRow(after.rows[0], nickname: "Alice", name: "Alice Example", address: "alice@example.com")
        assertRow(after.rows[1], nickname: "Bob", name: "Bob Jones", address: "bjones@example.com")
        XCTAssertTrue(after.unusedBytes.isEmpty)
    }

    func testMaxNicknamesDropsTheOldest() throws {
        let file = try self.file("max")
        XCTAssertEqual(["Carol", "Bob"], nicknames(file))
    }

    func testMaxNicknamesZeroKeepsOne() throws {
        let file = try self.file("max0")
        XCTAssertEqual(["Bob"], nicknames(file))
        assertRow(file.rows[0], nickname: "Bob", name: "Bob Jones", address: "bjones@example.com")
    }

    func testShorterCacheLeavesUnusedBytes() throws {
        /// Three rows were written first; with MaxNicknames 1 the next session wrote one row over the start of the
        /// file and left the rest.
        let data = try getData(name: "outlook98_maxload", fileExtension: "nick")
        let file = try NICKFile(data: data)
        XCTAssertEqual(["Carol"], nicknames(file))
        XCTAssertEqual(1099 - 371, file.unusedBytes.count)
        XCTAssertEqual(data.suffix(from: 371), file.unusedBytes)
    }

    func testProfileName() throws {
        let file = try self.file("profile")
        assertRow(file.rows[0], nickname: "Alice", name: "Alice Smith", address: "asmith@example.com")
    }

    func testMovedFromTheWindowsFolder() throws {
        let file = try self.file("windir")
        XCTAssertEqual(["Bob", "Alice"], nicknames(file))
    }

    func testNicknamePathElsewhere() throws {
        let file = try self.file("elsewhere")
        XCTAssertEqual(["Alice"], nicknames(file))
    }

    func testRowKeptAfterTheContactIsDeleted() throws {
        let file = try self.file("removed")
        XCTAssertEqual(["Alice", "Bob"], nicknames(file))
        assertRow(file.rows[0], nickname: "Alice", name: "Alice Smith", address: "asmith@example.com")
    }

    func testReadOnlyFileIsNotWritten() throws {
        let file = try self.file("readonly")
        XCTAssertEqual(["Alice"], nicknames(file))
    }

    func testTruncatedFile() throws {
        /// The first 200 bytes of one.nick. Outlook 98 couldn't read it, so it left it as it was.
        XCTAssertThrowsError(try self.file("truncated"))
    }

    func testCountsLargerThanTheFile() throws {
        /// A row count of 5 followed by the text "not a row set". Outlook 98 ended with an access violation when it read
        /// this file; NK2Reader reports it as malformed.
        XCTAssertThrowsError(try self.file("corrupt"))
    }

    func testEmptyFile() throws {
        XCTAssertThrowsError(try self.file("empty")) { error in
            guard case NK2ReadError.emptyFile = error else {
                return XCTFail("\(error)")
            }
        }
    }

    func testEmptyString() throws {
        /// Outlook 98 writes an empty PT_STRING8 value as a count of 0 and no bytes.
        var data = Data()
        func u32(_ value: UInt32) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        u32(1)
        u32(2)
        u32(0x6001001E); u32(0); u32(0); u32(0); u32(0)
        u32(0x3001001E); u32(0); u32(0); u32(0); u32(2); data.append(contentsOf: [0x41, 0x00])
        let file = try NICKFile(data: data)
        XCTAssertEqual("", file.rows[0].nickName)
        XCTAssertEqual("A", file.rows[0].displayName)
        XCTAssertTrue(file.unusedBytes.isEmpty)
    }

    static var allTests = [
        ("testOne", testOne),
        ("testMostRecentFirst", testMostRecentFirst),
        ("testLookupMovesToFront", testLookupMovesToFront),
        ("testChoosingAgainReplacesTheRow", testChoosingAgainReplacesTheRow),
        ("testMaxNicknamesDropsTheOldest", testMaxNicknamesDropsTheOldest),
        ("testMaxNicknamesZeroKeepsOne", testMaxNicknamesZeroKeepsOne),
        ("testShorterCacheLeavesUnusedBytes", testShorterCacheLeavesUnusedBytes),
        ("testProfileName", testProfileName),
        ("testMovedFromTheWindowsFolder", testMovedFromTheWindowsFolder),
        ("testNicknamePathElsewhere", testNicknamePathElsewhere),
        ("testRowKeptAfterTheContactIsDeleted", testRowKeptAfterTheContactIsDeleted),
        ("testReadOnlyFileIsNotWritten", testReadOnlyFileIsNotWritten),
        ("testTruncatedFile", testTruncatedFile),
        ("testEmptyFile", testEmptyFile),
        ("testEmptyString", testEmptyString),
    ]
}
