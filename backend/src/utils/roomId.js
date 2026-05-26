/**
 * Deterministic 1-to-1 room id: sort the two user ids and join with `_`.
 * Same pair always resolves to the same room — required for chat history pagination.
 */
function buildRoomId(userIdA, userIdB) {
  const a = String(userIdA);
  const b = String(userIdB);
  return a < b ? `${a}_${b}` : `${b}_${a}`;
}

module.exports = { buildRoomId };
