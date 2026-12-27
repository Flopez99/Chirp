# Chirp frontend | From a field observation to a private bird journal

**Reading guide for the web release at `ccf2f73`.** The examples follow one observation through Flutter. The small cleanup on this branch is called out at the end. Start with sections 1–3 for an interview overview, then use the other sections to answer follow-up questions. The companion [backend guide](../../../chirp_backend_flask/docs/reading/BACKEND.md) explains what happens after an HTTP request reaches Flask.

## 1. How I would introduce the project

> I built Chirp so a birder can look up a species, record where and when they saw it, and revisit their sightings on a map. I used Flutter for the interface and a Python API backed by PostgreSQL. One of the more interesting problems was making a catalogue of over eleven thousand species feel responsive. The app displays the part it already knows, searches the entire catalogue through the API and keeps an older, slower request from overwriting a newer result. A second challenge was privacy. The server now uses the signed-in account to decide which sightings it can return.

That description makes three claims you can demonstrate. Search for a bird outside the loaded page. Open a detail page to show richer data than the search row. Explain why a signed-in user cannot fetch another user's list by changing a query parameter. Avoid quoting a speedup or accuracy rate without measurements.

## 2. Draw this on a whiteboard

```mermaid
flowchart LR
  H[Firebase Hosting] -->|HTML, JS and assets| U[Flutter in the browser]
  U -->|catalogue summaries| C[(Hive on device)]
  U -->|JSON and multipart HTTP| F[Flask on Render]
  F --> P[(PostgreSQL)]
  F -->|identify photo| A[OpenAI]
  U -->|anonymous session| I[Firebase Auth]
  U -->|original photo| S[Firebase Storage]
  U -->|map tiles and markers| G[Google Maps]
  U -->|coordinates for a place label| N[Nominatim]
```

The browser downloads a compiled Flutter application. Subsequent screen changes run inside that application. Firebase Hosting serves static files and rewrites unknown web paths to `index.html`. It does not run Python. The client constructs a separate URL for Flask. A working login screen therefore proves very little about database health.

| Responsibility | Code to open | Why it lives there |
|---|---|---|
| Startup and theme | [main.dart](../../lib/main.dart) | Initializes Flutter and Firebase and provides account state above the screen tree. |
| Account display | [UserProvider](../../lib/providers/user_provider.dart) | Shares username and ID without passing them through every constructor. |
| Session and private API calls | [SightingRepository](../../lib/utils/sighting_repository.dart) | Attaches one authorization header consistently to reads and writes. |
| Catalogue data | [BirdRepository](../../lib/utils/bird_repository.dart) | Shares page state, in-flight work and details across screens. |
| HTTP and parsing | [BirdApiService](../../lib/services/bird_api.dart), [Bird](../../lib/models/bird.dart), [BirdSighting](../../lib/models/bird_sighting.dart) | Convert HTTP responses into objects the UI understands. |
| Device persistence | [BirdCache](../../lib/utils/bird_cache.dart) | Saves catalogue entries between launches independently of private sightings. |
| Local interaction | [screens](../../lib/screens) | Owns form fields, timers, search state, loading flags and map controllers. |

The code uses a mix of patterns. The catalogue has a service and repository. Login, registration and photo identification still make HTTP requests from their screens. Describe this as an incremental architecture. A consistent service layer would make timeouts, error handling and testing easier to share.

## 3. What happens when I open Chirp?

1. [main.dart](../../lib/main.dart) ensures platform bindings are ready before asynchronous Firebase initialization. The initialization is awaited and errors are caught. A performance helper records the first rendered frame. Startup does not fetch the whole catalogue.
2. A `ChangeNotifierProvider` creates `UserProvider`. The Material app presents [LoginScreen](../../lib/screens/login_screen.dart). [ResponsiveLayout](../../lib/widgets/responsive_layout.dart) selects mobile below 600 logical pixels, tablet from 600, and desktop from 1,000. The home screen has a separate navigation breakpoint at 800.
3. Login initialization attempts Firebase anonymous sign-in if necessary. That creates a storage identity. A Firebase failure can leave uploads unavailable while Flask login still works.
4. [Registration](../../lib/screens/register_screen.dart) sends username, email and password to `POST /register`. A 201 response leads back to login. The user still needs to sign in.
5. `POST /login` returns an access token. Flutter calls `GET /me` with the bearer token to learn the account's ID and name. On success it sets the in-memory token on the sighting repository, updates Provider and replaces the login route with [HomePage](../../lib/screens/home_page.dart).
6. Logout clears both the repository session and Provider values. A full web reload also loses the in-memory Flask token. The anonymous Firebase identity has a separate lifetime. There is no automatic Flask session refresh in this release.

**Why keep the ID if the token identifies the user?** A username and ID help render the screen and construct models. Only Flask can authorize access. A person can modify a running client or send their own HTTP request. The private API takes ownership from the verified token and rejects a conflicting ID.

## 4. Catalogue performance, explained with a search

Imagine I have opened the first hundred birds and type “mallard”. Searching those hundred entries alone would make a valid species look missing.

**First render.** [BirdCataloguePage](../../lib/screens/bird_catalogue_page.dart) subscribes to a broadcast stream of catalogue snapshots. It reads the cached index and asks for a page of 100 summaries. Hive uses the `bird_index_box` box with one entry per bird. The cache can migrate an older single-list entry. The repository tracks IDs in display order and keeps a map for fast replacement. A row appearing in both cache and network is shown once.

**Scrolling.** A shared pending future prevents two scroll events from starting two loads of the same page. The server returns `items` and `nextCursor`. A cursor is the last numeric bird ID seen. The next request asks for higher IDs. When the cursor is null the repository stops paging. A full final page can result in one extra empty request. Cached entries alone do not prove the catalogue is complete.

**Searching.** A 300 ms debounce waits for a typing pause. Local matches can appear first. A nonempty search still goes to `/birds/search` with a maximum of 200 results on this screen. A generation counter increments on input changes. If “mall” finishes after “mallard”, the older response is discarded. Clearing the query invalidates outstanding results too. The guard prevents an incorrect display, though the old HTTP request may still use network resources.

**Opening the result.** The [detail screen](../../lib/screens/bird_detail_page.dart) needs more information than a list row. The repository can request `/birds/by-species/{code}` and cache the richer object separately. The numeric bird ID orders pages, the species code links sightings to a catalogue record, and names support display and lookup. Their roles differ.

**Engineering tradeoffs.** Hive improves repeat visits but cached data can become stale. The index can grow and snapshots rebuild lists. Search failures fall back to local matches, which can look complete even when partial. The API service applies a 20-second timeout to catalogue requests. It uses Flutter's `compute` for page parsing. Web execution does not guarantee background parallelism. Avoid promising full offline use or a dedicated browser worker.

## 5. Walk through saving one Mallard

```mermaid
sequenceDiagram
  actor Person
  participant Form as LogSightingPage
  participant API as Flask
  participant Store as Firebase Storage
  participant DB as PostgreSQL
  Person->>Form: Choose a photo and location
  opt Ask for suggestions
    Form->>API: POST /identify-bird with image
    API-->>Form: Ranked alternatives
  end
  Person->>Form: Confirm Mallard and submit
  opt Photo selected
    Form->>Store: Upload bytes under Firebase UID
    Store-->>Form: Download URL
  end
  Form->>API: POST /sightings/add with token and JSON
  API->>DB: Insert sighting and photo references
  DB-->>API: Commit
  API-->>Form: 201 with saved sighting
  Form-->>Person: Success and return to previous screen
```

[LogSightingPage](../../lib/screens/log_sighting_page.dart) holds draft choices in widget state. A person can select a species manually without a photo. Opening the empty dropdown uses up to 50 loaded entries. Typing queries the remote catalogue. The observation date initially uses the device clock and can be changed.

**Identification is optional.** The released screen sends the file as a multipart field called `image`. The backend returns up to five alternatives. The dialog displays the leader and at most three runners-up. The label “High confidence” starts at 130 points and “Good match” at 105. These thresholds use a heuristic score. A score of 130 does not mean 130% certainty. Choosing a suggestion only fills the form. No sighting exists until submission.

**Location is optional.** [MapPickerPage](../../lib/screens/map_picker_page.dart) accepts a tap or a current-location request. A denied location permission need not stop manual selection. [GeocodeService](../../lib/utils/geocode_service.dart) sends the coordinates to Nominatim for a readable label. Google Maps renders the map. The form checks that the selected coordinates still match before applying an asynchronous label. The coordinates and a fallback label can survive a failed lookup.

**The photo takes two paths.** Identification sends image bytes to Flask for analysis. Saving uploads the selected original to Firebase Storage under `users/{firebaseUid}/sightings/{temporaryId}/{photoId}`. The temporary ID groups the upload before PostgreSQL assigns a sighting ID. Flutter puts the returned download URL into `photoUrls`. The Flask request carries the species code, time, optional coordinates and descriptive fields along with that array. A database backup contains references, not the image bytes.

**What if the upload succeeds but the save fails?** The database transaction cannot undo a separate Firebase upload. An orphaned file may remain. A useful improvement would assign each submission a stable operation ID, make retries idempotent and reconcile unused uploads. Test interrupted submissions before claiming exactly-once saves.

## 6. How one sighting appears in three places

- [Latest Finds](../../lib/screens/latest_finds_page.dart) loads the signed-in account's sightings, reverses the received list and filters by text, location and day. The server does not guarantee chronological order. For reliable newest-first display, sort explicitly by observation time and a stable tie breaker.
- [My Aviary](../../lib/screens/my_aviary_page.dart) also sends a user ID filter. Flask verifies it against the session. Both views are personal in this release. A future public feed needs a separate consent and visibility design.
- [Bird Map](../../lib/screens/bird_map_page.dart) excludes rows missing either coordinate, collects unique species codes and preloads bird details before building markers. A sighting can appear in the list and correctly be absent from the map. Sequential detail requests can slow the first map render.
- [Sighting detail](../../lib/screens/sighting_detail_page.dart) displays an individual observation and its photos. Species detail describes the bird generally. Editing a catalogue profile should not change a person's observation date or notes.

## 7. Where privacy ends today

The deployed Flask release rejects anonymous sighting requests. The last inspection of Firebase Storage found that a signed-in Firebase session could read other users' files when the path was known. The app can create that session anonymously. Writes were restricted to the matching Firebase UID. A Flask user ID is not a Firebase UID. Download URLs may also grant access independently of the app session.

An owner-only design needs a durable mapping between the account and storage identity across devices, a plan for old objects and download links, and tests with two users. Changing only the UI would leave direct storage access untouched. Review the current rules before relying on this historical observation.

## 8. Questions worth rehearsing

**Why use Provider and a repository?** Provider lets widgets react to a small shared account state. The catalogue repository coordinates multiple consumers, network requests and cached objects. A typing timer belongs to the screen that cancels it. Different state lifetimes explain the split.

**Why use two cloud providers?** Static delivery, file uploads, relational queries and Python image processing have different needs. The cost is separate failure modes and two identity systems. The Render outage demonstrated this when the UI loaded while a catalogue query failed.

**How would I prove a change helped?** Measure time to first useful catalogue rows with a warm and empty cache. Replay two searches with responses arriving in reverse order. Compare request counts while scrolling. For bird ID, measure first-choice accuracy and top-five coverage against labeled photos separately from elapsed time. Unit tests alone cannot establish recognition accuracy.

**What would I improve next?** Start with storage access and visible session-expiry errors. Then address paginated sightings, reliable ordering, upload retries and map loading. These are proposals, not shipped features.

## 9. Release boundaries

The privacy release is the reference for this guide. The documentation branch removes unused catalogue-loading code and its bundled sample JSON entry, an unused fixed URL and style constants, anonymous UID logging and an obsolete secure-storage write after registration. The original JSON remains in the repository. The app already used an in-memory token for login.

The separate `feature/bird-identification` branch contains crop selection, confirmed dates and a different suggestion format. It also contains other setup work. Check its merge status before presenting those changes as released. Web is the verified target. Android still needs its own Firebase registration and configuration, app ID, signing and device testing.
