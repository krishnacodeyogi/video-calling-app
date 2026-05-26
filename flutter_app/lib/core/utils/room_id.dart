/// Mirror of backend logic — same pair always resolves to the same room id.
String buildRoomId(String a, String b) {
  return a.compareTo(b) < 0 ? '${a}_$b' : '${b}_$a';
}
