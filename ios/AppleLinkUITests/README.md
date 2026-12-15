# Deferred prepared-study UI harness

This optional harness is not part of the first functional Apple release gate.
Run 49577895404 failed before test execution: Xcode generated an empty test
product name and reported multiple commands producing `-Runner.app/PlugIns/.xctest`.
No cold or warm prepared-study journey passed in that run. The earlier run
49571815099 stopped at the real system Open confirmation and also does not prove
study continuation.

Before re-enabling this harness, repair its generated test-target build settings,
then verify the actual system Open button and matching rendered study route.
A successful `simctl openurl` command alone is not acceptance. Normal launch,
OS Keychain and real same-network sign-in have priority in the default workflow.
