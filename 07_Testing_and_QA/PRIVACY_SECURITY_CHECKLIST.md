# Privacy and reliability checks
- [ ] SEC-001 merged release manifest no unnecessary internet permission (inspect without signing/distribution)
- [ ] SEC-002 no broad media/all-files permissions
- [ ] SEC-003 no unauthorized remote processing; fresh install airplane mode and connected network observation
- [ ] SEC-004 no private text in logs
- [ ] SEC-005 no private DB/fixtures committed
- [ ] SEC-006 legacy + Android 12 backup exclusions; device transfer if second phone available
- [ ] SEC-007 bound SQL
- [ ] SEC-008 archive-only path handling
- [ ] SEC-009 explicit share
- [ ] SEC-010 no credentials in repo
- [ ] SEC-011 accurate privacy notices
- [ ] SEC-012 internal storage verified
Additional: interruption import/OCR/deletion; low storage; permissions denial; rotation; background/foreground; rapid tapping; update/migration retains data; cache clear does not delete archive. Uninstall/data clear only on disposable synthetic archive after explicit owner approval. No tests executed. Airplane mode proves offline operation, not absence of connected network traffic.
