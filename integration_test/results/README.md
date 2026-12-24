# Integration test results

`scripts/run_tests.ps1` writes these files here after each run on the phone (they are not committed):

- `functional.csv`: `id,name,result,notes`, one row per case F01 to F30. The result is PASS, FAIL, SKIP (no network or no test account) or MANUAL (not automated).
- `performance.csv`: `action,run1,run2,run3,average,notes`, in seconds.
- `run.json`: when the run started, whether the network and the test account were there, and the failure details.

See `docs/testing.md`.
