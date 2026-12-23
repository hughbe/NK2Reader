# Bugs in Outlook's handling of the autocomplete list

This page lists the ways Outlook mishandles its autocomplete list (the nickname cache) that came up while the formats
were worked out. Each entry says what was done and what Outlook did. [NICK.md](NICK.md) describes the `.NICK` file of
Outlook 98 and 2000, and [NK2.md](NK2.md) the `.NK2` file and stream of later versions.

## 1. Outlook 98 ends when a `.NICK` file's counts are larger than the file

**What happens.** A `.NICK` file whose row count is larger than the rows the file holds makes Outlook 98 end with an
access violation the first time it checks a typed name. Outlook shows no message and doesn't write the file, so a later
start reads the same file again until it is deleted or repaired.

**How it was seen.** Outlook 98 ran one session and wrote a one-row cache. The file was then replaced with these
17 bytes, a row count of 5 followed by the text "not a row set":

```
05 00 00 00 6E 6F 74 20 61 20 72 6F 77 20 73 65 74
```

In the next session, a name was typed in a new message's To box. Outlook loaded the cache and started to look up
the name, and then ended with an access violation in `MSVCRT.DLL` (exit code `0xC0000005`). The file was left as it
was. This file is `Tests/NK2ReaderTests/Resources/outlook98/outlook98_corrupt.nick`.

**Files Outlook 98 does reject.** A file of 0 bytes, and the first 200 bytes of a valid one-row file, gave an empty
cache with no message, and Outlook didn't write either file. So Outlook 98 handles a file that ends inside a row,
but not every file whose counts claim more data than there is.

**Cause.** For each row, Outlook multiplies the number of properties by 16 to get the size of the memory to allocate, in
32 bits and without checking that the result fits. In this file the first row's number of properties is `0x20746F6E`, the
text "not ". Sixteen times that is `0x20746F6E0`, which is cut to `0x0746F6E0`. Outlook allocates that much memory, but the
row still says that it has `0x20746F6E` properties, so code that goes through the properties reads past the end.

**Versions.** The crash was seen in Outlook 98 (OUTLLIB.DLL 8.5). The load functions of later versions were run on their
own, on a list of one row whose number of properties was set to `0x10000001`, for which the size is cut to 16 bytes:

| Version | Result |
| --- | --- |
| Outlook 2000, 2002, 2003 and 2007 | Loaded without an error, as one row that says it has `0x10000001` properties and has memory for one |
| Outlook 2010 | Still reading after 2.5 million reads, when the run was stopped |
| Outlook 2013 and later | Refused with `E_OUTOFMEMORY` |

The number of rows has the same problem, multiplied by 12, in Outlook 2000, 2002 and 2003: with `0x15555556` rows they
loaded the list without an error.

**Avoiding it.** Delete the file, or replace it with a valid one, before starting Outlook. NK2Reader reports the file as
malformed (it throws an error) rather than reading past its end.

## 2. Outlook 2000 to 2007 load a file that was cut short

**What happens.** When a `.NICK` or `.NK2` file ends too early, these versions usually load it without an error and use
zeros, or whatever was in memory, for what is missing. A row can lose the end of its text or gain an empty property. The
next save writes the damaged list back, so the damage becomes permanent.

**How it was seen.** One list of one row was cut at every length, and each version's load function ran on each part. The
`.NK2` versions refused the file only when it ended in its first 4 bytes. Outlook 2002 also gave an error
when it ended between the row's first property tag and its text. For example, a file that ended after 41 bytes, in the
middle of the nickname "alice", gave a row whose nickname was cut short.

**Cause.** Outlook checks whether each read failed, and not how many bytes it returned. Reading past the end of the data
isn't an error for the stream it uses.

**Versions.** Outlook 2000, 2002, 2003 and 2007. Outlook 2010 and later refuse a stream that ends early.

**NK2Reader** throws an error when a file ends inside a row.

## 3. Outlook 2002 to 2007 leave old rows at the end of the .NK2 file

**What happens.** When the list gets shorter, the end of the previous list stays in the file. Outlook doesn't read it, but
names and addresses that the user removed from the list can still be found in the file.

**How it was seen.** Each version saved a list of one row over its own file with two rows. The file kept its length, and the
second person's address was still in it. These files are `outlook2002_shorter.NK2`, `outlook2003_shorter.NK2` and
`outlook2007_shorter.NK2` in `Tests/NK2ReaderTests/Resources/saved`.

**Cause.** Outlook writes the list from the start of the file and doesn't set the file's end afterwards. Outlook 98 and
Outlook 2000 do the same with the `.NICK` file (see [NICK.md](NICK.md#bytes-after-the-row-set)).

**NK2Reader** returns these bytes as `unusedBytes`.

## 4. Outlook 2003 and 2007 don't skip the extra information

**What happens.** The format has room for extra information between the rows and the time. Outlook 2003 and 2007 read its
size and then read the time straight away, so they take the first 8 bytes of the extra information as the time.

**How it was seen.** A list with the 10 bytes "0123456789" as extra information loaded with the bytes "01234567" as its
time. No version writes extra information, so this matters only for files from other programs.

**Versions.** Outlook 2003 and 2007. Outlook 2002 doesn't read the time. Outlook 2010 and later skip the extra
information in their own stream, but their import of an `.NK2` file has the same mistake (read from the code).

## 5. Outlook can read past the end of text that has no terminating zero

**What happens.** Outlook copies text from the file into memory of the size the file gives, and relies on the file for the
terminating zero. When there is none, the text can continue with whatever comes after it in memory, and Outlook saves
that with the list.

**How it was seen.** The name "Bob" was stored without its terminating zero. Outlook 2019's functions gave "Bobtlook" and more
after it. In the other versions the memory after the text happened to hold a zero. With a name of a single byte, seven of the
ten versions from Outlook 2002 on gave characters that weren't in the file.

**Versions.** Outlook 2002 and later all read the text the same way. Outlook always writes the terminating zero, so this
needs a file that is damaged or that another program wrote.
