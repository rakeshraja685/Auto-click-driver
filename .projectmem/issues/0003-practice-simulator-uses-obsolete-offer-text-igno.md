# #0003 Practice simulator uses obsolete offer text, ignores distance/profile rules in expected outcomes, and hides native errors.

- 2026-12-10T07:07:49Z `issue`: Practice simulator uses obsolete offer text, ignores distance/profile rules in expected outcomes, and hides native errors. [lib/screens/test_sandbox_screen.dart:85]
- 2026-12-10T07:17:40Z `attempt`: Replaced obsolete simulator payloads with labelled fare and independent pickup/trip distances. Displays native rule decisions/reasons; propagates unavailable-engine errors instead of false blocked results. (partial)
