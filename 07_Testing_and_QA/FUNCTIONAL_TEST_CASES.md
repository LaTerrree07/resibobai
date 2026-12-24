# Functional test cases — 67 baseline cases
Use only synthetic fixtures. For each row record device/build, exact steps (precondition: relevant milestone implemented), actual output and status. For interruption/low-storage tests use isolated disposable test data; no real phone file deletion. All unperformed.
| ID | Scenario/action | Expected | Status |
|---|---|---|---|
| APP-001 | First launch | Onboarding appears | Not performed |
| APP-002 | Skip onboarding | Home opens | Not performed |
| APP-003 | Restart after onboarding | Onboarding not repeated | Not performed |
| APP-004 | Switch tabs | Home Library Search work | Not performed |
| APP-005 | Android Back | Predictable navigation | Not performed |
| APP-006 | Return from details | Search/scroll retained | Not performed |
| APP-007 | Empty archive | Helpful empty state | Not performed |
| IMP-001 | Import single | Saved image displayed | Not performed |
| IMP-002 | Import multiple | All valid images saved | Not performed |
| IMP-003 | Cancel picker | No records | Not performed |
| IMP-004 | Corrupt image | Clear error no crash | Not performed |
| IMP-005 | Unsupported format | Safely rejected | Not performed |
| IMP-006 | Insufficient storage | No false success or corrupt record | Not performed |
| IMP-007 | Interrupt copy | Safe recovery | Not performed |
| IMP-008 | Delete synthetic original | Private copy retained | Not performed |
| IMP-009 | Restart | Images persist | Not performed |
| IMP-010 | Duplicate import | Independent records | Not performed |
| OCR-001 | Clear text | Reference text recognized | Not performed |
| OCR-002 | Receipt | Readable transaction details | Not performed |
| OCR-003 | Conversation | Message text extracted | Not performed |
| OCR-004 | Filipino/Bisaya | Readable Latin text recognized | Not performed |
| OCR-005 | No text | No-text status | Not performed |
| OCR-006 | Blurry | Honest outcome no crash | Not performed |
| OCR-007 | Fresh offline install | Bundled OCR works | Not performed |
| OCR-008 | Interrupt OCR | Pending recovered | Not performed |
| OCR-009 | Retry failed | Existing copy processed | Not performed |
| OCR-010 | Multiple images | Accurate progress responsive UI | Not performed |
| CAT-001 | Receipt rules | Receipts | Not performed |
| CAT-002 | Chat rules | Chats | Not performed |
| CAT-003 | Study rules | Work & Study | Not performed |
| CAT-004 | Notes rules | Notes | Not performed |
| CAT-005 | Meme rules | Memes | Not performed |
| CAT-006 | Unknown | Others | Not performed |
| CAT-007 | Ambiguous | Others | Not performed |
| CAT-008 | Repeated keyword | One score per rule | Not performed |
| CAT-009 | Manual correction | Persists | Not performed |
| CAT-010 | Retry after manual | Manual retained | Not performed |
| SRC-001 | OCR keyword | Correct matches | Not performed |
| SRC-002 | Case variants | Same results | Not performed |
| SRC-003 | Partial word | Substring found | Not performed |
| SRC-004 | Reference number | Correct image | Not performed |
| SRC-005 | Filename | Correct record | Not performed |
| SRC-006 | Filter | Only matching category | Not performed |
| SRC-007 | Absent term | No results | Not performed |
| SRC-008 | Clear | Guidance | Not performed |
| SRC-009 | Percent/underscore | Literal match | Not performed |
| SRC-010 | Rapid typing | Latest query wins | Not performed |
| SRC-011 | Paging | Correct pages no duplicates | Not performed |
| SRC-012 | Highlight | Actual match | Not performed |
| ARC-001 | Details | Correct image metadata | Not performed |
| ARC-002 | Zoom | Original image accessible | Not performed |
| ARC-003 | Copy | Correct text | Not performed |
| ARC-004 | Share | Android sheet | Not performed |
| ARC-005 | Cancel delete | Record retained | Not performed |
| ARC-006 | Confirm delete | Private file and row removed | Not performed |
| ARC-007 | Check gallery original | Untouched | Not performed |
| ARC-008 | Missing archive file | Unavailable state | Not performed |
| ARC-009 | Interrupt deletion | Safe recovery | Not performed |
| ARC-010 | Change category | All views update | Not performed |
| SET-001 | Light | Correct palette | Not performed |
| SET-002 | Dark | Correct palette | Not performed |
| SET-003 | System | Follows Android | Not performed |
| SET-004 | Restart theme | Persists | Not performed |
| SET-005 | Grid/list | Preference retained | Not performed |
| SET-006 | Storage usage | Actual size | Not performed |
| SET-007 | Privacy info | Accurate description | Not performed |
| SET-008 | Licenses | Acknowledgments | Not performed |
