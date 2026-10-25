# rules

first get yourself familiar with this project by reading the PLAN.md , README.md , and TODO.md

- dont guess or estimate, when in doubt, ask the user.
- never ever commit credentials or private urls
- for every feature done, ask the user to verify its working and only then commit and push
- with any issues related to performance or timing, we will use a real device, but ask the user to reproduce the issue and you will monitor the logs. do not execute the test yourself. creating screenshots and analyzing them takes a long time and we want to be efficient.
- for every code change, make sure the apk can be build using the command `.flutter/flutter/bin/flutter build apk --debug`
- releases are tag-driven: pushing a branch alone does NOT trigger the GitHub release workflow (`.github/workflows/release.yml` only fires on `v*` tags). Full release routine: bump version in pubspec.yaml → commit → push branch → `git tag vX.Y.Z` on the release commit → `git push origin vX.Y.Z`. CI then builds and publishes the GitHub release automatically.
