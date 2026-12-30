/// Thresholds for flagging a patient under "Per revisar".
/// These are placeholders for clinicians, not clinical limits.
library;

/// Minimum 4-week drop in global points (0..100 scale) that triggers review.
const int dropPoints = 5;

/// Number of 7-day windows spanned by the 4-week comparison.
const int dropWeeks = 4;

/// Days without any recorded activity that triggers an inactivity flag.
const int idleDays = 7;
