# NK2Reader

NK2Reader reads the autocomplete list of every version of Outlook that has one, from Outlook 98 to Microsoft 365: the names
and addresses that Outlook suggests in an address box.

| Version | Where the list is | Read it with |
| --- | --- | --- |
| Outlook 98 and 2000 | `.NICK` file | `NICKFile` |
| Outlook 2002, 2003 and 2007 | `.NK2` file | `NK2File` |
| Outlook 2010 and later | `Stream_Autocomplete_….dat` file, and the same stream in the mailbox | `NK2File` |

## Example Usage

Add the following line to your project's SwiftPM dependencies:
```swift
.package(url: "https://github.com/hughbe/NK2Reader", from: "1.0.0"),
```

```swift
import NK2Reader

let data = try Data(contentsOf: URL(fileURLWithPath: "<path-to-file>.nk2"))
let file = try NK2File(data: data)
for row in file.rows {
    print(row.displayName!)
}
```

Outlook 98 and Outlook 2000 keep the nickname cache in a `.NICK` file instead. `NICKFile` reads one:

```swift
let file = try NICKFile(data: Data(contentsOf: URL(fileURLWithPath: "<path-to-file>.NICK")))
for row in file.rows {
    print(row.nickName!, row.emailAddress!)
}
```

[Docs/NICK.md](Docs/NICK.md) describes the `.NICK` format, where Outlook keeps the file, the registry values that
control it, and which versions of Outlook read and write it. [Docs/NK2.md](Docs/NK2.md) describes the `.NK2` file and the
stream, and what each version writes. [Docs/OutlookBugs.md](Docs/OutlookBugs.md) lists the ways Outlook mishandles them.
