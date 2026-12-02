---
kind: add
ticket: REV-2
clauses: { add: ["2.4", "5.5"], clarify: ["1.5", "2.1"] }
tier: 2
emergency: false
---

**Why:** the adopt delta's open question 1 and a backward-check flag, decided by the spec owner on 2026-12-02.

- **1.5, 2.1, 2.4 (open question 1, byte order mark):** release 1.7 dropped a leading UTF-8 byte order mark on
  open and never wrote it back, so the first save changed the file. The mark is now kept: the document's text
  never shows it (1.5, clarified), the document remembers that the file had it, and saving writes it back (2.4,
  new). A file without the mark, and a new document, never gain one; 2.1 (clarified) allows the mark as the only
  thing ever added. Only the one leading mark is the byte order mark; a second U+FEFF after it is a character of
  the text and is kept as such (1.1).
- **5.5 (flag, `app/DocumentRevertHostAdapter.swift`):** when the tab has no window, the Revert to Last Opened
  confirmation is shown as an application-modal alert instead of a sheet. Adopted as is.

**Expected radius:** document-files and `app/`. Contract changes in
`units/document-files/contract/DocumentFilesContract.swift`:
- `DocumentTextEncoding.byteOrderMark` (new constant, `[0xEF, 0xBB, 0xBF]`);
- `DecodedDocumentText` (new struct: `text`, `hasByteOrderMark`);
- `TextFileDocument.hasByteOrderMark` (new requirement; implemented by `MarkdownDocument`, the only conformer);
- `DocumentFilesEntryPoint.decodeFile(_:)` and `encodeText(_:byteOrderMark:)` (new; `decodeText` and
  `encodeText(_:)` stay, now documented as the mark-free forms of these);
- `DocumentRevertHost.confirmRevertToLastOpened()` doc comment names the 5.5 fallback (no signature change).

Consumers: `app/` uses `MarkdownDocument` through `DocumentGroup` (no call changes needed) and implements
`DocumentRevertHost` (behaviour unchanged). Existing evidence for 1.5 (`EF BB BF 61` → "a") and 2.1 still holds.
The round trip through a real file (open, edit, save) can only be seen in the running app, since SwiftUI's
read and write configurations can't be made by a test; `decodeFile` and `encodeText(_:byteOrderMark:)` give the
model-level evidence.
