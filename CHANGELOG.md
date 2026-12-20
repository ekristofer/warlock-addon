# Changelog

## 0.1.0 (unreleased)

First build of the shard orb.
- Orb in the middle of the screen: total soul shards, with soul bag and loose counts under it. Drag to move; the place is kept.
- Loose-shard limit (default 10, change with `/sk limit N`). Over it, the count turns red and a "Delete N shards" button appears. One click starts removing the extra loose shards, one at a time, and the button shows how many are left. The chat reports only the shards the bags confirm, and says so if the game stops early. Soul bag shards are never touched.
- Delete is refused in combat and while something is on the cursor.
- `/sk show`, `/sk hide`, `/sk reset`.
- Automated tests under `tests/`.
