# Bugs in Outlook's handling of the nickname file

This page lists the ways Outlook mishandles its nickname file that came up while the `.NICK` samples were made.
Each entry says what was done and what Outlook did. [NICK.md](NICK.md) describes the format and how Outlook
normally reads and writes the file.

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

**Cause.** Not traced. Where in Outlook's reader the count is trusted, and which malformed files crash it, wasn't
worked out.

**Versions.** Seen in Outlook 98 (OUTLLIB.DLL 8.5). Outlook 2000 uses the same reader for `.NICK` files, and Outlook
2002 and 2003 read a `.NICK` file when there is no `.NK2` file, but those versions weren't run on this file.

**Avoiding it.** Delete the `.NICK` file, or replace it with a valid one, before starting Outlook. NK2Reader reports
the file as malformed (it throws an error) rather than reading past its end.
