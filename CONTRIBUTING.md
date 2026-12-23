# Contributing

## Development

### Prerequisites

- [Dart SDK](https://dart.dev/get-dart) >= 3.10.0

### Setup

```bash
git clone https://github.com/aashishvanand/airport-data-dart.git
cd airport-data-dart
dart pub get
```

### Running Tests

```bash
dart test
```

### Running Analysis

```bash
dart analyze --fatal-infos
dart format --output=none --set-exit-if-changed .
```

## CI/CD

### How CI Works

Every push to `main` and every pull request targeting `main` triggers the **CI** workflow, which runs:

- `dart analyze --fatal-infos`
- `dart format --output=none --set-exit-if-changed .`
- `dart test`, on the lowest supported SDK and on stable, and a check of the lite build
- `dart run tool/check_data.dart`, which validates the dataset and checks that the generated files are up to date
- `dart pub publish --dry-run`

A weekly **Data sync check** fails when airport-data-js has a newer dataset.

### How Publishing Works

Publishing to [pub.dev](https://pub.dev/packages/airport_data) is fully automated via GitHub Actions using [OIDC authentication](https://dart.dev/tools/pub/automated-publishing). It is triggered by pushing a git tag that matches the pattern `v*.*.*`.

pub.dev requires the publish to come from a **tag ref** (not a branch). The `pub.dev` GitHub Actions environment is configured with required reviewers, so every publish requires manual approval. GitHub fails a run that
nobody approves within 30 days, before any step has run; this is how v1.0.3 failed to publish.

## Releasing a New Version

### Step 1: Update the version

Edit `pubspec.yaml` and bump the `version` field:

```yaml
version: 1.1.0  # bump from previous version
```

### Step 2: Update the changelog

Add a new section at the top of `CHANGELOG.md`:

```markdown
## 1.1.0

- Description of what changed
```

### Step 3: Commit and push to main

```bash
git add pubspec.yaml CHANGELOG.md
git commit -m "release: v1.1.0"
git push origin main
```

This triggers several workflows. Wait for **CI** to pass on this exact commit; the others do not check the package.

### Step 4: Create and push the tag

The tag **must** match the version in `pubspec.yaml` and follow the pattern `v<version>`:

```bash
git tag v1.1.0
git push origin v1.1.0
```

This triggers the **Publish to pub.dev** workflow.

### Step 5: Approve the deployment

1. Go to [GitHub Actions](https://github.com/aashishvanand/airport-data-dart/actions)
2. Click the **"Publish to pub.dev"** run for your tag
3. Click **"Review deployments"**
4. Approve the `pub.dev` environment

The package will be published to [pub.dev/packages/airport_data](https://pub.dev/packages/airport_data).

### Quick Reference

```bash
# Full release flow (after editing pubspec.yaml and CHANGELOG.md)
git add pubspec.yaml CHANGELOG.md
git commit -m "release: v1.1.0"
git push origin main
# Wait for CI to pass, then:
git tag v1.1.0
git push origin v1.1.0
# Go to GitHub Actions → Approve the deployment
```

## Updating Airport Data

To regenerate the embedded airport data from an updated `data/airports.json`:

```bash
dart run tool/generate_embedded_data.dart
dart run tool/check_data.dart
```

This regenerates `lib/src/airport_data_embedded.dart`, `lib/src/airport_data_embedded_lite.dart` and
`data/airports.json.gz`, and checks them. Commit all three. The full
release procedure is in `.claude/skills/update-airport-data/SKILL.md`.
