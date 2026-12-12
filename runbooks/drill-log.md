# Drill log: blue-green deploy and rollback

Traffic: continuous requests during every drill. Result: 752 of 752 returned 200.

| Drill | Result |
|---|---|
| Good release | Health gate passed, traffic switched |
| Broken release | Health gate failed, traffic stayed on the live color |
| Manual rollback | Previous color live again in about 1 second |

## Two script bugs found by the drills
1. A failed deploy stopped the idle color, which destroyed the previous
   release, so rollback had nothing to return to. Now the previous release is restored.
2. Rollback ran before the restored container was ready. Now deploy waits for health.
