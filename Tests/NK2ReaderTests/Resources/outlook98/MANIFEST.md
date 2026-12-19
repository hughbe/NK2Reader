# Outlook 98 nickname files

Outlook 98 (OUTLOOK.EXE and OUTLLIB.DLL 8.5 from its CD, with the MAPI that its setup installs) wrote these files
while it ran in the WindowsHarness Windows emulator. The profile was named "Outlook" unless a file says otherwise. It
held a personal folders file and the Outlook Address Book, and its Contacts folder held these contacts:

| Name | E-mail address |
| --- | --- |
| Alice Example | alice@example.com |
| Alice Smith | asmith@example.com |
| Bob Example | bob@example.com |
| Bob Jones | bjones@example.com |
| Carol Example | carol@example.com |
| Carol White | cwhite@example.com |

Each first name matches two contacts. To add a nickname, the driver pressed Ctrl+N, typed the first name in the
message's To box, pressed Tab twice and typed "Hello". The name check then underlined the first name, because it was
ambiguous. The driver right-clicked the name and chose a contact from the menu, which listed both contacts, "Create
New Address for ...", "Address Book..." and the edit commands. In a first session it then closed the message without
saving it; in a later session on the same machine it sent the message to the Outbox instead (Alt+S). Each session
ended with File > Exit. In this table, "Alice → Alice Smith" means that "Alice" was typed and Alice Smith was chosen.

A file whose name has no session number is the file after the only session, or after the last session when the file
of an earlier session is not included.

| File | How it was made | Contents |
| --- | --- | --- |
| `outlook98_one.nick` | One session: Alice → Alice Smith. | One row, 371 bytes. |
| `outlook98_order1.nick` | One session: Alice → Alice Smith, then Bob → Bob Jones, then Carol → Carol White, each in a new message. | Carol, Bob, Alice. |
| `outlook98_order2.nick` | A second session on the same machine after `order1`: "alice" typed in lower case in a new message, and the message sent. | Alice, Carol, Bob. No row was added; the row for "Alice" moved to the front. |
| `outlook98_rechoose1.nick` | One session: Alice → Alice Smith, then Bob → Bob Jones. | Bob, Alice (Alice Smith). |
| `outlook98_rechoose2.nick` | A second session after `rechoose1`: "Alice" typed, the menu opened on the name, Alice Example chosen, and the message sent. | Alice (Alice Example), Bob. |
| `outlook98_max.nick` | `MaxNicknames` set to 2 before the first start; Alice, Bob and Carol added as in `order1`. | Carol, Bob. |
| `outlook98_max0.nick` | `MaxNicknames` set to 0 before the first start; Alice → Alice Smith, then Bob → Bob Jones. | Bob. |
| `outlook98_maxload.nick` | The `order1` session, then a second session with `MaxNicknames` set to 1: "Carol" typed and the message sent. | Carol, then 728 bytes left from the three-row file. |
| `outlook98_profile.nick` | The profile was named "Pat: Home/Work"; Alice → Alice Smith. Outlook wrote `C:\WINDOWS\APPLICATION DATA\Microsoft\Outlook\Pat  Home Work.NICK`. | Alice. |
| `outlook98_windir.nick` | The `one` session; then its file moved to `C:\WINDOWS\Outlook.NICK` and `NicknamePath` set to that path; then a second session: Bob → Bob Jones. Outlook copied the file to `C:\WINDOWS\APPLICATION DATA\Microsoft\Outlook\Outlook.NICK`, set `NicknamePath` to that path, and wrote the cache there. This is the file at the new path. | Bob, Alice. |
| `outlook98_elsewhere.nick` | The folder `C:\Data` made and `NicknamePath` set to `C:\Data\names.dat` before the first start; Alice → Alice Smith. Outlook kept `NicknamePath` and wrote the cache to `C:\Data\names.dat`. | Alice. |
| `outlook98_removed.nick` | The `rechoose1` session, then a second session that deleted the contact Alice Smith, typed "Alice" in a new message and sent it. | Alice (Alice Smith), Bob. |
| `outlook98_readonly.nick` | The `one` session, then the file's read-only attribute set, then a second session: Bob → Bob Jones. Outlook didn't write the file. | Alice. |
| `outlook98_truncated.nick` | The first 200 bytes of the `one` file, then a session: Bob → Bob Jones. Outlook couldn't parse the file and didn't write it. | The 200 bytes, unchanged. |
| `outlook98_empty.nick` | An empty file, then a session: Bob → Bob Jones. Outlook couldn't parse the file and didn't write it. | 0 bytes, unchanged. |
| `outlook98_corrupt.nick` | The `one` session, then the file replaced with 17 bytes: a row count of 5 and the text "not a row set"; then a session: Bob typed in a new message. Outlook ended with an access violation in `MSVCRT.DLL` when it checked the name, and didn't write the file (see `Docs/OutlookBugs.md`). | The 17 bytes, unchanged. |

Unless the table says otherwise, the file was at `C:\WINDOWS\APPLICATION DATA\Microsoft\Outlook\Outlook.NICK`, and
Outlook wrote that path to `NicknamePath` under
`HKEY_CURRENT_USER\Software\Microsoft\Office\8.0\Outlook\AutoNameCheck`.

With `NoNicknames` set to 1, Outlook made no file and didn't write `NicknamePath`, so there is no file for it.
