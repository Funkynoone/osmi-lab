/// Light client-side check so an obviously wrong address is caught on the
/// tablet. The email script validates again before sending.
bool looksLikeEmail(String value) {
  final s = value.trim();
  return RegExp(r'^[^\s@,;<>]+@[^\s@,;<>]+\.[A-Za-z]{2,}$').hasMatch(s);
}
