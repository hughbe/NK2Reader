# The autocomplete list of Outlook 2002 and later (.NK2 and Stream_Autocomplete)

Outlook 2002 and later suggest names as the user types in an address box. The names and addresses come from the
autocomplete list, also called the nickname cache. `NK2File` reads it from either of the places Outlook has kept it:

- Outlook 2002, 2003 and 2007 keep it in a file with the extension `.NK2`.
- Outlook 2010 and later keep it in a stream. It is stored in the mailbox, and in a local file whose name starts with
  `Stream_Autocomplete_`, in the `RoamCache` folder of Outlook's local application data folder.

Outlook 98 and Outlook 2000 keep a simpler list in a `.NICK` file, which [NICK.md](NICK.md) describes. Outlook 97 has
no such list.

This document was worked out from the code of each version and by running each version's own load and save functions on
the sample files and on made-up lists, some of them damaged. It adds to Microsoft's
[description of the stream](https://docs.microsoft.com/en-us/office/client-developer/outlook/mapi/autocomplete-stream).
[OutlookBugs.md](OutlookBugs.md) lists what Outlook gets wrong.

## Layout

All numbers are little-endian.

| Size | Field |
| --- | --- |
| 4 | Signature, `0xBAADF00D` |
| 4 | Major version: 10 in an `.NK2` file, 12 in the stream |
| 4 | Minor version |
| 4 | Number of rows |
| variable | The rows, one after another |
| 4 | Number of bytes of extra information, which Outlook always writes as 0 |
| variable | The extra information |
| 8 | The time the list was last changed, as a `FILETIME`. Outlook 2002 doesn't write it. |

A row is a 4-byte number of properties and then the properties.

### What each version writes

| Version | Kept in | Major version | Minor version | Time |
| --- | --- | --- | --- | --- |
| Outlook 2002 | `.NK2` file | 10 | 0 | No |
| Outlook 2003 | `.NK2` file | 10 | 1 | Yes |
| Outlook 2007 | `.NK2` file | 10 | 1 | Yes |
| Outlook 2010, 2013, 2016, 2019, 2021, 2024 and Microsoft 365 | Stream | 12 | 0 | Yes |

Each version loads only its own major version, and ignores the minor version. Outlook 2010 and later can also import an
`.NK2` file, and accept only major version 10 there.

### Property

Each property is the 16 bytes of a 32-bit `SPropValue` structure, followed by the value's data for seven types. The
64-bit versions of Outlook write the same 16 bytes, although the structure is 24 bytes in their memory.

| Size | Field |
| --- | --- |
| 4 | Property tag: the type in bits 0 to 15 and the identifier in bits 16 to 31 |
| 4 | Padding, which can hold anything |
| 8 | Value union |
| variable | Value data, for the types below only |

| Type | Value data |
| --- | --- |
| `PT_STRING8` (`0x001E`) | A 4-byte count n, then n bytes: ANSI text with a terminating zero |
| `PT_UNICODE` (`0x001F`) | A 4-byte count n of bytes, then n bytes: UTF-16 text with a terminating zero |
| `PT_BINARY` (`0x0102`) | A 4-byte count n, then n bytes |
| `PT_CLSID` (`0x0048`) | 16 bytes, with no count |
| `PT_MV_BINARY` (`0x1102`) | A 4-byte number of values, then each value as for `PT_BINARY` |
| `PT_MV_STRING8` (`0x101E`) | A 4-byte number of values, then each value as for `PT_STRING8`. Outlook 2007 and later only. |
| `PT_MV_UNICODE` (`0x101F`) | A 4-byte number of values, then each value as for `PT_UNICODE`. Outlook 2007 and later only. |

A property of any other type is the 16 bytes alone. For `PT_I2`, `PT_LONG`, `PT_BOOLEAN`, `PT_SYSTIME`, `PT_ERROR` and
the other types that fit, the value is in the union. For `PT_OBJECT` and the remaining multiple-value types, such as
`PT_MV_LONG`, the union holds a count and a pointer from Outlook's memory, and the values themselves aren't in the file.
For the seven types above, the union means nothing in the file.

When Outlook 2002 or later loads a list, it turns each `PT_STRING8` value that isn't empty into `PT_UNICODE`, and it
saves it that way. Text ends at its first zero. A count of 0 means empty text.

Outlook 2003 keeps at most the number of rows that its `MaxNicknames` setting gives, from 1 to 16,384. It drops the
rows after them when it loads a file.

If a row has the same property twice, Outlook keeps both. NK2Reader returns the first.

### The properties of a row

The first property of a row is the nickname, the text that the user's typing is compared with. The others describe the
address. These are specific to the list:

| Property | Meaning |
| --- | --- |
| `PR_NICK_NAME_W` (`0x6001001F`) | The nickname |
| `PR_DROPDOWN_DISPLAY_NAME_W` (`0x6003001F`) | The text shown in the list of suggestions |
| `PR_NICK_NAME_WEIGHT` (`0x60040003`) | How strongly the row is suggested: rows used more have a larger weight |

Outlook 2003 adds the last two to rows that don't have them when it loads a file. Outlook 2010 halves every weight that
is more than 1 when at least seven days have passed since it last did so.

## Bytes after the list

Outlook 2002, 2003 and 2007 write the list over the existing `.NK2` file from its start and don't shorten the file. When
the new list is shorter, the end of the old one stays after it. `NK2File` returns these bytes as `unusedBytes`. Outlook
ignores them.

In a file from Outlook 2002, the bytes after the extra information count are all left over, because there is no time.
NK2Reader recognises such a file by its version, 10 with minor version 0, and gives no time for it.

## Damaged lists

| What is wrong | Outlook 2002, 2003 and 2007 | Outlook 2010 and later | NK2Reader |
| --- | --- | --- | --- |
| Another signature or major version | Refused | Refused | Throws |
| Ends inside a row | See [bug 2](OutlookBugs.md#2-outlook-2000-to-2007-load-a-file-that-was-cut-short) | Refused | Throws |
| Ends after the rows, without the count or the time | Loaded | Refused | Reads an `.NK2` file, throws for a stream |
| Extra information that isn't empty | Not skipped: Outlook 2003 and 2007 read its first 8 bytes as the time | Skipped | Skipped |
| Bytes after the end | Ignored | Ignored | Kept in `unusedBytes` |

## How this was checked

The load and save functions of Outlook 2002, 2003, 2007, 2010, 2013, 2016, 2019, 2021, 2024 and Microsoft 365 ran in a
Windows emulator, called on their own without starting Outlook. Each version loaded 146 lists: the sample files,
one list for each property type, odd strings and counts, and one list cut at every byte. Apart from the differences
this document gives, all versions that share a major version gave the same rows.
`Tests/NK2ReaderTests/Resources/saved/SAVED.md` describes the lists that each version saved.

These were read from the code and not run: finding the file, the import of an `.NK2` file by Outlook 2010 and later,
`MaxNicknames`, and what Outlook 2003 and 2010 do to the weights.
