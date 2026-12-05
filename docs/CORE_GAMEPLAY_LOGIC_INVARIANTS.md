# Core Gameplay Logic Invariants

This document is the minimum correctness contract for the Android-first playable build. A UI message must never claim a state transition that the domain model and local repository did not commit.

## Player and character

1. The current MVP creates one protagonist. A second create request must fail without overwriting the first save.
2. Character experience, level, attributes, title, realm, and faction reference are loaded from the character save. The home screen must not display invented placeholder values as player state.
3. Experience awards and attribute allocation are persisted before the UI reports success.
4. A failed save must leave the visible character state unchanged and show an error.
5. Concurrent taps must not apply the same stale character snapshot more than once.

## Factions

1. A faction has exactly one leader; the leader must be a member.
2. Founding a faction writes the faction record and the protagonist's faction reference in one database transaction.
3. A failed founding operation must leave neither a partial faction nor a changed character reference.
4. The current build does not implement recruitment, task contribution, resource donations, or faction resource generation. The UI must not invent these actions or grant resources without a corresponding ledger entry.

## Worlds and exploration

1. A generated seed determines the generated world. New explorations must avoid reusing IDs already present in the saved archive.
2. A world can only be preserved once. The archive record and the protagonist's exploration experience reward are committed in one transaction.
3. A failed preservation transaction must not leave a partial archive or award experience.
4. Destroying a current exploration is irreversible, requires confirmation, and grants no refund or reward until a real recovery rule exists.
5. Fusion requires exactly two distinct, saved, preserved parent worlds.
6. Fusion consumes both parents and saves the fused result in one transaction. If any precondition fails, neither parent may be consumed.
7. The fused result remains preserved after restart and retains both parent IDs as lineage.
8. Fusion identity is deterministic for a given unordered parent pair and must not depend on the order in which the parents are supplied.
9. The archive list is ordered chronologically so “fuse the latest two” means the two most recently preserved worlds.

## UI and persistence

1. Destructive actions require a confirmation that names what will be consumed or destroyed.
2. Loading must finish before world actions become available; this prevents a late archive load from overwriting a newly created archive in memory.
3. Success messages are shown only after the corresponding persistence operation succeeds.
4. If a feature is session-only or a demonstration, the UI and guide must say so explicitly.
5. The beginner guide must describe current behavior and limitations, not planned behavior.

## Required verification before an Android test build

- Flutter analyze has no issues.
- All unit and widget tests pass.
- Character creation uniqueness, faction founding rollback, exploration reward idempotency, fusion parent consumption, fused-world persistence, and UI confirmation behavior are covered by tests.
- The Android debug APK build and artifact upload both succeed.
- Cloud build success is not equivalent to a physical-device installation test; device validation must be reported separately.
