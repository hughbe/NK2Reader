# NK2Reader

NK2Reader is a reader of Outlook autocomplete streams (nk2 files).

## Example Usage

Add the following line to your project's SwiftPM dependencies:
```swift
.package(url: "https://github.com/hughbe/NK2Reader", from: "1.0.0"),
```

```swift
import NK2Reader

let data = Data(contentsOfFile: "<path-to-file>.nk2")!
let file = try NK2File(data: data)
for row in files.rows {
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
control it, and which versions of Outlook read and write it. [Docs/OutlookBugs.md](Docs/OutlookBugs.md) lists the ways Outlook mishandles the file.
