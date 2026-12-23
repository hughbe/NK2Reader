# The Outlook 98 and Outlook 2000 nickname file (.NICK)

Outlook 98 and Outlook 2000 keep their nickname cache in a file with the extension `.NICK`. Outlook 2002 replaced
it with the `.NK2` file that `NK2File` reads and [NK2.md](NK2.md) describes. `NICKFile` reads a `.NICK` file.

This document describes the file's layout, where Outlook keeps it, the registry values that control it, and which
versions of Outlook read and write it. It was worked out from Outlook 98's code (OUTLLIB.DLL 8.5) and from files
Outlook 98 wrote while it ran in a Windows emulator. `Tests/NK2ReaderTests/Resources/outlook98/MANIFEST.md` lists
those files and the steps that made each one. Outlook 2000's own load and save functions were also run, on those files and
on made-up ones.

## What the cache holds

Outlook 98 checks the names typed in a message's To, Cc and Bcc boxes against the address books. When a typed name
matches more than one entry, Outlook underlines it, and a right click on it shows a menu of the matching entries.
When the user picks an entry from that menu, Outlook adds a row to the nickname cache. The row holds the typed text
(the nickname) and the properties of the chosen entry.

The next time the user types the same text, the name check finds it in the cache and uses the cached entry without
asking again. The comparison ignores case: "alice" finds the row added for "Alice", and the row keeps "Alice".

The cache is ordered by use, most recent first:

- A new row goes at the front.
- A row that a typed name matches moves to the front.
- Picking an entry for a nickname that is already in the cache replaces that row and puts it at the front.
- When the cache is full (see `MaxNicknames`), adding a row drops the last row.

Deleting the contact that a row points to doesn't remove the row. In the emulator runs, a nickname whose contact had
been deleted still resolved to the cached entry, and the message was sent to it.

## Layout

The file holds a row set and nothing else. All numbers are little-endian. Unlike the `.NK2` file, it has no
signature, no version numbers, no extra information block and no time stamp.

### Row set

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 4 | Number of rows |
| 4 | variable | The rows, one after another |

### Row

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 4 | Number of properties |
| 4 | variable | The properties, one after another |

### Property

Each property is the 16-byte `SPropValue` structure as Outlook had it in memory, followed by the value's data for
the three types that have data outside the structure.

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 4 | Property tag: the type in bits 0 to 15 and the identifier in bits 16 to 31 |
| 4 | 4 | Padding (`dwAlignPad`); the value is whatever was in memory |
| 8 | 8 | Value union |
| 16 | variable | Value data, for `PT_STRING8`, `PT_BINARY` and `PT_CLSID` only |

The value data for each type is:

| Type | Value data |
| --- | --- |
| `PT_STRING8` (`0x001E`) | A 4-byte count n, then n bytes: the string in the system's ANSI code page with its terminating zero. An empty string is written as a count of 0 and no bytes. |
| `PT_BINARY` (`0x0102`) | A 4-byte count n, then n bytes. The union's first 4 bytes also hold n. |
| `PT_CLSID` (`0x0048`) | 16 bytes, the GUID. |
| Any other type | None. The value is the union: `PT_LONG`, `PT_BOOLEAN`, `PT_ERROR` and the other fixed-size types are read from it. |

For `PT_STRING8`, `PT_BINARY` and `PT_CLSID` the union holds a pointer from Outlook's memory, which means nothing in
the file. Outlook writes no data for `PT_UNICODE` or the multiple-value types, so a file can't hold their values; in
practice the cache holds none of them, because Outlook asks for ANSI properties.

Outlook reads the whole file into memory and parses the row set from its start. Bytes after the row set are
ignored. A file that ends before the row set does can't be parsed.

### The properties of a row

The first property of every row is the nickname, the text that was typed, as `PR_NICK_NAME` (`0x6001001E`). This is
the ANSI form of the `.NK2` file's `PR_NICK_NAME_W` (`0x6001001F`).

The other properties are the ones Outlook asks the chosen address book entry for, in this order:

| Property | Tag |
| --- | --- |
| `PR_DISPLAY_NAME` | `0x3001001E` |
| `PR_ENTRYID` | `0x0FFF0102` |
| `PR_ADDRTYPE` | `0x3002001E` |
| `PR_EMAIL_ADDRESS` | `0x3003001E` |
| `PR_TRANSMITABLE_DISPLAY_NAME` | `0x3A20001E` |
| `PR_OBJECT_TYPE` | `0x0FFE0003` |
| `PR_DISPLAY_TYPE` | `0x39000003` |
| `PR_SEARCH_KEY` | `0x300B0102` |
| `PR_SEND_RICH_INFO` | `0x3A40000B` |
| `PR_SEND_INTERNET_ENCODING` | `0x3A710003` |

A property the entry doesn't have is written as type `PT_ERROR` (`0x000A`) with the error code in the union. For an
Outlook Address Book entry, `PR_SEND_INTERNET_ENCODING` is written this way, as `0x3A71000A` with `MAPI_E_NOT_FOUND`
(`0x8004010F`). `NICKFile` keeps such properties in each row's `errorCodes`.

Outlook adds a row only for an entry whose object type is `MAPI_MAILUSER` (6) or `MAPI_DISTLIST` (8).

### Bytes after the row set

Outlook writes the cache over the existing file, starting at offset 0, and doesn't set the file's end. When the new
row set is shorter than the file, the end of the earlier contents stays in the file after it. `NICKFile` returns
these bytes as `unusedBytes`. Outlook 2000 does the same, except that it sets the file's length to 0 when there is no cache
to write. In the emulator runs, a file that held three rows was written with one row, and the
file kept its length of 1,099 bytes: 371 bytes of row set and 728 bytes left from before.

## Where Outlook keeps the file

### The file name

The file is named after the MAPI profile: the profile's name (`PR_PROFILE_NAME` (`0x3D12001E`) of the profile section
`{00020D0A-0000-0000-C000-000000000046}`) followed by `.NICK`. If Outlook can't get the name, it uses `outlook.nick`.

Before adding the extension, Outlook changes the name so that it can be a file name:

- Each of the characters `"` `*` `,` `.` `/` `:` `;` `<` `=` `>` `?` `[` `\` `]` `|` becomes a space. The second byte
  of a double-byte character is left alone.
- If the whole name is one of the device names `CON`, `AUX`, `COM1` to `COM4`, `LPT1` to `LPT4`, `PRN` or `NUL`
  (compared with case), optionally followed by `:` or `::`, its last character becomes `_`.

For example, the profile "Pat: Home/Work" has the file `Pat  Home Work.NICK`, with two spaces.

### The folder

The default folder is `Microsoft\Outlook` in the user's Application Data folder. Outlook finds Application Data in
this order and creates `Microsoft\Outlook` in it if it isn't there:

1. The shell's `CSIDL_APPDATA` folder.
2. The `AppData` value of `HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders`.
3. `Application Data` in the folder that holds the user's desktop folder. Outlook finds the desktop folder from the
   shell's `CSIDL_DESKTOPDIRECTORY` folder, or else from the `Desktop` value of the same `Shell Folders` key.
4. `Profiles\<user name>\Application Data` in the Windows folder, with `Default User` when there is no user name.
   Outlook goes straight to this step when it can't open the `Shell Folders` key.

Outlook keeps the folder it finds for the rest of the session.

### The NicknamePath value

The first time Outlook needs the file's path, it stores it in the `NicknamePath` value described below, and from
then on it uses that value:

- If `NicknamePath` isn't there, Outlook uses the default folder and file name, and writes the path to
  `NicknamePath`.
- If `NicknamePath` is the file name in the Windows folder (for example `C:\WINDOWS\Outlook.NICK`), Outlook copies
  that file to the default folder, without replacing a file already there, and changes `NicknamePath` to the new
  path. The file in the Windows folder stays.
- Any other value is used as the file's path. In the emulator runs, `C:\Data\names.dat` was used as given, and
  Outlook wrote the cache there.

### When Outlook reads and writes the file

Outlook loads the cache the first time it checks a typed name in a session. It writes the cache when it releases
its name checking object, which in the emulator runs was when Outlook exited. In between, the file stays open for
reading and writing, and other programs can only read it.

- A missing file is an empty cache. Outlook creates the file when it writes the cache.
- If the file can be read but not written (a read-only file, for example), Outlook uses the cache for the session but
  doesn't write it.
- If Outlook can't parse the file, including a file of 0 bytes or a file that ends inside a row, it starts with an
  empty cache, keeps the names picked during the session in memory, and doesn't write the file. The file stays as it
  was until it is deleted or repaired.
- A file whose counts are larger than the data it holds can instead make Outlook 98 end with an access violation.
  [OutlookBugs.md](OutlookBugs.md) describes the file that did this, and why.

### The profile property used before the file

Before it reads the file, if `NicknamePath` isn't set, Outlook 98 looks for the cache in the MAPI profile: property
`0x60000102` of the profile section `{61605E33-2AC7-CE11-B6EA-00AA00A40365}`, in the same row set layout. If the
property is there, Outlook uses it as the cache, writes it to the file, and deletes the property from the profile.
None of the emulator runs had this property.

## Registry values

Outlook 98 reads these values from `HKEY_CURRENT_USER\Software\Microsoft\Office\8.0\Outlook\AutoNameCheck`.

| Value | Type | Meaning |
| --- | --- | --- |
| `NicknamePath` | `REG_SZ` | The full path of the nickname file. Outlook writes it the first time it needs the path. |
| `MaxNicknames` | `REG_DWORD` | The most rows the cache holds. The default is 64. Values below 1 are taken as 1 and values above 16,384 as 16,384. When Outlook loads a cache with more rows than this, it drops the rows after the first `MaxNicknames`. |
| `NoNicknames` | `REG_DWORD` | When not 0, Outlook keeps no nickname cache: it reads no file, writes none, and doesn't write `NicknamePath`. |

In the emulator runs, `MaxNicknames` set to 2 kept the two most recent of three nicknames, 0 kept one, and 1 cut a
loaded cache of three rows to its first row.

## Versions of Outlook

| Version | OUTLLIB.DLL | Nickname cache |
| --- | --- | --- |
| Outlook 97 | 8.0 and 8.01 | None. The name check resolves typed names against the address books only. |
| Outlook 98 | 8.5 | `.NICK` file, as described here. |
| Outlook 2000 | 9.0 | `.NICK` file. It builds the name the same way, reads all of Outlook 98's sample files that Outlook 98 can read, and writes the same layout. Unlike Outlook 98, it loads a file that ends inside a row (see [OutlookBugs.md](OutlookBugs.md)), and it writes to a file that had 0 bytes. |
| Outlook 2002, 2003 and 2007 | 10.0 and later | `.NK2` file. |
| Outlook 2010 and later | None: the code is in OUTLOOK.EXE | A stream in the mailbox. |

Outlook 2002 and Outlook 2003 build the file name with `.NK2` (default `outlook.nk2`). When they load the cache they
first try the `.NK2` file, which must start with `0xBAADF00D` and have major version `0x0A`. If there is no `.NK2`
file, they read the `.NICK` file with the same name, then the profile property described above. After reading a
`.NICK` file, they close it. When they write the cache, they create the `.NK2` file.

The `.NK2` file's row set has the same layout as the `.NICK` file's, with these differences: `PT_UNICODE` strings
and lists of strings and binary values have their data after the structure, the strings are usually `PT_UNICODE`, and
the row set is between a header and an end, which [NK2.md](NK2.md) describes.

## Sources in Outlook 98's code

These addresses are in OUTLLIB.DLL 8.5 (SHA-256 `e7cd04c59084128c0f489318c8ea073ca4d960c80588b6b2eb46edb60893a527`,
image base `0x6E3F0000`).

| Address | What it does |
| --- | --- |
| `0x6E765F38` | Creates the cache and reads `NoNicknames`. |
| `0x6E765FE1` | Builds the file name from the profile name. |
| `0x6E453D80` | Changes the profile name so that it can be a file name. |
| `0x6E45B6AD` | Reads and writes `NicknamePath`, and copies a file from the Windows folder. |
| `0x6E41AEA7` | Finds the Application Data folder and creates `Microsoft\Outlook`. |
| `0x6E766115` | Loads the cache: the profile property, then the file, then `MaxNicknames`. |
| `0x6E7663D8` | Writes the cache to the file. |
| `0x6E7EEFCF`, `0x6E7EEEC0`, `0x6E7EED32` | Write a row set, a row and a property. |
| `0x6E7EF022`, `0x6E7EEF10`, `0x6E7EEDEE` | Read a row set, a row and a property. |
| `0x6E7665AB` | Adds a row at the front, replacing a row with the same nickname. |
| `0x6E7666D6` | Finds a row by nickname, ignoring case. |
| `0x6E766718` | Looks a nickname up and moves its row to the front. |
| `0x6E7673D6` | Opens the chosen entry, gets its properties, and adds the row. |
