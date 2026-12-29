// Short URL key for a patient so no email appears in the browser address.
import 'dart:convert';

/// Returns the 32-bit FNV-1a hash of [email] as eight lowercase hex digits.
String patientKey(String email) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(email.trim().toLowerCase())) {
    hash ^= byte;
    // 16-bit split keeps every intermediate product exact in JS numbers.
    final lo = hash & 0xffff;
    final hi = (hash >> 16) & 0xffff;
    hash = (lo * 0x01000193 + (((hi * 0x0193) & 0xffff) << 16))
        .toUnsigned(32);
  }
  return hash.toRadixString(16).padLeft(8, '0');
}
