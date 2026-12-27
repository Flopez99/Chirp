# Frontend handoff | Chirp

## Establish state first

This is the Flutter client in Flopez99/Chirp (public). Its sibling is ../chirp_backend_flask. The parent directory is not a Git repository. Check each checkout separately. Never assume identical branch names imply identical release status.

~~~powershell
git status -sb
git branch -vv
git log -4 --oneline
git diff --stat main develop
gh pr list --state open
~~~

Privacy baseline: frontend ccf2f73, backend 94c8bd3. PRs 2 and 3 implemented and released account filtering. At documentation time develop and main had identical trees before cleanup. Local branch feature/base-documentation contains documentation and cleanup. Check remote state before assuming it shipped. Use feature/* or fix/* from current develop, PR into develop, then a separate release PR to main. Render has auto-deployed backend main. Firebase Hosting previously required a separate publish. Do not merge unrelated work as part of a release.

## Branch divergence

PR 1 in each repository concerns feature/bird-identification. The privacy baseline uses a multipart image, traits and a catalogue scorer. The other branch adds optional crop and context, structured visual suggestions, a resolver, more tests and CI changes. Its backend adds dev.py, start.ps1, backup_local.py and /ready. Confirm file presence before invoking any of them. Reconcile both READMEs, privacy changes and test environments during integration. Preserve account enforcement. Do not infer which implementation is live from the number of tests on another branch.

## Change map

- Entry and platform targeting: lib/main.dart, lib/config/api_config*.dart and firebase.json. Host routing is evaluated in the platform implementation. Keep client secrets out of source. The public Firebase identifiers are not server credentials.
- Identity: lib/screens/login_screen.dart calls /login and /me, then SightingRepository.setSession and UserProvider.setUser. HomePage clears both. Registration returns to login. No refresh path. Anonymous Firebase sign-in has a different identity and lifetime.
- Catalogue: lib/screens/bird_catalogue_page.dart → lib/utils/bird_repository.dart → lib/services/bird_api.dart → lib/utils/bird_parser_isolate.dart and lib/models/bird.dart. Preserve the in-flight guard, cursor handling, per-ID merge, separately cached full details and generation check. Hive keys use bird_index_box and bird: prefix. Search must reach the whole catalogue.
- Observation: lib/screens/log_sighting_page.dart owns ID, species selection, geocoding, upload and submission. lib/models/bird_sighting.dart maps JSON. lib/utils/sighting_repository.dart adds the token. Latest Finds, My Aviary, map and detail screens consume overlapping data. Verify all after a shape change.
- Map: distinguish picking a location from rendering saved markers. Widget tests simulate platform permissions. Avoid requiring physical GPS for unit tests.
- Privacy: avoid printing Firebase UIDs, location-bearing URLs and response bodies. Do not globally cache personal sightings. A Firebase anonymous session can survive Flask logout. Verify separate account sessions in one browser and across devices before claiming photo isolation.

## Tests

Repository tests inject fetchers instead of using Hive. Login tests use a mock client. Map picker tests use platform-interface fakes. The two example tests exercise standalone examples only. Existing coverage does not prove real account login, expired-session recovery, Firebase uploads or live ID accuracy. Pair any API change with [the backend contract](../../../chirp_backend_flask/docs/agents/API.md) when checked out together.

## Open work and handoff format

Priority risks at this checkpoint include broad authenticated Firebase photo reads, bearer-style links, no durable mapping between Flask accounts and anonymous Firebase UIDs, unauthenticated model-cost routes, token expiry UX and the free database expiration. Recheck these before taking action. The hosting site is https://chirp-60b12.web.app and the API is https://chirp-backend-6dhr.onrender.com. Historical live verification covered the web asset, Mallard search and anonymous 401s. It did not include an authenticated photo round trip.

At handoff record both branch names and SHAs, changed files, contracts or migrations, tests run and outcomes, unresolved issues, deployment targets actually changed, and the next safe action. Keep secrets and personal data out. See [operations](OPERATIONS.md) and the [interview guide](../reading/FRONTEND.md).
