# Lists saved by each version of Outlook

Each version's own load and save functions made these files. They ran in the WindowsHarness Windows emulator, called on
their own without starting Outlook. The people in them are made up.

| Files | How they were made |
| --- | --- |
| `outlook2002_saved.NK2`, `outlook2003_saved.NK2`, `outlook2007_saved.NK2`, and `outlookNNNN_saved.dat` for Outlook 2010, 2013, 2016, 2019, 2021, 2024 and 365 | A list of two rows was built by hand, for Alice Smith and Bob Jones. The version loaded it and saved it. |
| `outlook2002_shorter.NK2`, `outlook2003_shorter.NK2`, `outlook2007_shorter.NK2` | The version loaded a list of Alice's row alone, and saved it over its `_saved` file. The end of the longer list is still in the file. |
| `outlook2000_order1.nick`, `outlook2000_maxload.nick` | Outlook 2000 loaded Outlook 98's file of the same name (see `../outlook98/MANIFEST.md`) and saved it. |

Bob's row also has one property of several types: `PT_STRING8` (which Outlook 2002 and later save as `PT_UNICODE`),
`PT_CLSID`, `PT_MV_BINARY`, `PT_MV_LONG` (which has no data in the file), `PT_I8`, `PT_ERROR` and `PT_SYSTIME`, and from
Outlook 2007 on `PT_MV_STRING8` and `PT_MV_UNICODE`. Outlook wouldn't write most of them itself.

The builds are Outlook 2000 9.0, 2002 10.0, 2003 11.0, 2007 12.0, 2010 14.0, 2013 15.0, 2016 16.0.4266, 2019 16.0.12026,
2021 16.0.14334, 2024 16.0.17932 and Microsoft 365 16.0.20625.
