# Android checklist: saved files that can't be read

iOS 0.5.1. SPEC, Shared logic: "Saved files that can't be read".

- [ ] One read tells no file, content, damaged or locked apart; damaged is set aside as `<name>.corrupt` in one step.
- [ ] A locked file is never written over; no stories are added and no corrections run meanwhile.
- [ ] The files are read again when the app comes to the front: the library's together, once all can be read; `tips.json` on
  its own.
- [ ] The corrections card and its Undo wait while the words can't be read.
- [ ] Only a text named `book-…` is deleted with its book or stored again.
- [ ] Port `StorageFailureTests`.
