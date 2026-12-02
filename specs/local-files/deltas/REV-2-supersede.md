---
kind: supersede
ticket: REV-2
clauses: { add: ["4.3"], clarify: ["2.1"], supersede: ["4.1"] }
tier: 2
emergency: false
---

**Why:** the spec owner's decisions S1 and S4 from the rebuild review (2026-12-02).

- **2.1 (S4):** folder access resolves symbolic links and `..` in the requested file's path and in the allowed
  folder's path before deciding whether the file is inside. A link inside an allowed folder that leads outside it
  is refused (`/Users/me/Docs/out → /etc`, Docs allowed: `/Users/me/Docs/out/hosts` → blocked). A missing file is
  judged by where its enclosing folders really are, so a missing file behind such a link is blocked, not
  unreadable. The stored `ImageFolderBookmarks` keys don't change.
- **4.1 → 4.3 (S1):** a followed link to a `localfile:` URL opens the file as a document in Markdown Studio,
  through the rendered pane's opener (`.document`, web-content-safety#2.7, #2.8), instead of in the file's
  default app.

**Expected radius:** `local-files` (`FolderAccess.canRead`; no contract change: `FolderAccessing.canRead` already
points at 2.1) and `rendered-pane` (followed links, through the contract change in web-content-safety's REV-2
delta). Evidence for 2.1 needs real symbolic links in a temporary folder (macOS temporary folders sit behind the
`/var` → `/private/var` link, which 2.1's last example covers). The source and evidence citing 4.1 move to 4.3.
