---
name: update-airport-data
description: Sync data/airports.json from airport-data-js into airport-data-dart, regenerate derived data files, check dependencies, bump the patch version and release. Use when the user says the JS library has new airport data, asks to update/sync airports, or asks for a data release.
---

# Update airport data (airport-data-dart)

`airport-data-js` is the source of truth for the dataset. This repo ships a copy of it.
Work from the repo root, with airport-data-js checked out next to it.

## 1. Get the new data

```bash
git checkout main && git pull --ff-only
git -C ../airport-data-js fetch origin
git -C ../airport-data-js show origin/main:data/airports.json > data/airports.json
git diff --stat data/airports.json   # nothing changed? stop, there is nothing to release
```

## 2. Scan field types before touching code

Upstream sometimes changes value types (for example, `""` became `null` for missing
`elevation_ft` / `runway_length` in JS 4.0.0). Compare old against new for every field:

```bash
git show HEAD:data/airports.json > /tmp/old_airports.json
python3 - <<'EOF'
import json
from collections import Counter
o = json.load(open('/tmp/old_airports.json')); n = json.load(open('data/airports.json'))
print('count', len(o), '->', len(n))
fields = sorted({f for a in o + n for f in a})  # optional fields may be absent from some records
for f in fields:
    co = Counter(type(a.get(f)).__name__ for a in o); cn = Counter(type(a.get(f)).__name__ for a in n)
    if co.keys() != cn.keys():
        print(f, dict(co), '->', dict(cn))
old = {(a['iata'], a['icao']) for a in o}
print('added', [(a['iata'], a['icao'], a['airport']) for a in n if (a['iata'], a['icao']) not in old])
EOF
```

If a field gains a new type (`NoneType`, `str` in a numeric field, and so on), check that the decoder below handles it
and add a test for it. Also read the top of `../airport-data-js/CHANGELOG.md` for data fixes and breaking type changes.

Decoder: `Airport.fromJson` in `lib/src/airport.dart`. It uses `?? ''` and `is num` checks, so it handles `null`.
`elevationFt` / `runwayLength` are exposed as `String`s (empty when missing), `elevationFeet` / `runwayLengthFeet` as
`num?`.

## 3. Regenerate derived files

These files are committed and must be regenerated:
```bash
dart run tool/generate_embedded_data.dart   # both lib/src/airport_data_embedded*.dart and data/airports.json.gz
dart run tool/check_data.dart               # validates the data and the generated files
```

## 4. Check for dependency updates

```bash
dart pub outdated
dart pub upgrade                     # pubspec.lock is not tracked
```
If a direct dependency is held back by its constraint, bump the constraint in `pubspec.yaml`. For dev dependencies
like `lints`, a major bump is fine as long as `dart analyze --fatal-infos` stays clean.
Also check `.github/workflows/*.yml` action versions.

## 5. Bump the version (patch for data-only updates)

Bump `version:` in `pubspec.yaml` and add a `## X.Y.Z` section at the top of `CHANGELOG.md`.
pub.dev rejects versions that already exist, so check `curl -s https://pub.dev/api/packages/airport_data` first.

## 6. Verify locally (same checks as CI)

```bash
dart analyze --fatal-infos
dart format --output=none --set-exit-if-changed .
dart test
dart run tool/check_data.dart
dart run --define=airport_data.lite=true tool/check_lite.dart
dart pub publish --dry-run   # after committing
```

If a test fails, confirm the failure comes from a real data change (new airport count, corrected
coordinates, and so on) before you update the expected value.

## 7. Commit and push main, then wait for CI

Stage explicit paths only. Never use `git add .`, because there are untracked local files.

```bash
git add pubspec.yaml CHANGELOG.md data/airports.json data/airports.json.gz lib/src/airport_data_embedded*.dart
git commit -m "feat: sync airport data with airport-data-js and bump version to X.Y.Z"
git push origin main
# The CI run of this exact commit; other workflows on main do not run these checks
gh run list --workflow ci.yml --commit "$(git rev-parse HEAD)"   # then: gh run watch <id> --exit-status
```

## 8. Release (only after CI is green for the commit you tag; publishing is irreversible)

pub.dev publishes from a tag ref, not a branch:
```bash
git tag vX.Y.Z main && git push origin vX.Y.Z
```
The `pub.dev` environment needs a manual approval. Tell the user to open Actions, go to "Publish to pub.dev",
choose "Review deployments" and approve it. Check the result at https://pub.dev/packages/airport_data.
