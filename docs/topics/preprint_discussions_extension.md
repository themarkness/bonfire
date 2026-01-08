## Preprint Discussions Extension (Sciety × Bonfire)

This document describes the **thin‑sliced implementation plan** for a Bonfire extension that lets scientific researchers:

- Paste or follow a link containing a **bioRxiv DOI**.
- Land on a dedicated **preprint page** showing minimal metadata (title, authors, abstract, DOI, source link).
- **Start or join a discussion** that can be public or routed into existing groups for more private “journal club”‑style conversations.

The target UX is based on the Sciety × Bonfire concept slides, especially **Page 7**, and related group flows (e.g. Option B/D) in `Sciety _ Bonfire.pdf` (`file://Sciety _ Bonfire.pdf`).

The aim is to ship value early, with each slice being:

- Small and self‑contained.
- Testable via LiveView + context tests.
- Usable on its own, even if later slices add more sophistication.

---

## Naming and High‑Level Shape

- **Extension name (working)**: `bonfire_preprints` (or `bonfire_sciety` if we want to lean into the partnership).
- **Namespace**: `Bonfire.Preprints` (or `Bonfire.Sciety`).
- **Core entities**:
  - `Preprint` – a minimal record keyed by **DOI**, with metadata and links.
  - **Discussion posts** – re‑use Bonfire’s existing “post/activity” model, associated to a `Preprint`.
  - **Group posts** – re‑use existing group/community infrastructure, optionally tagged to a `Preprint`.
- **Primary routes (implemented)**:
  - `/article` – "Welcome / enter DOI" page.
  - `/article/*doi` – canonical **preprint discussion** page.
  - `/article/*doi/discuss` – choice screen for **public vs private/group** discussions (future slice).

DOIs are passed around in the URL path directly using Phoenix's glob pattern (`*doi`) which captures path segments including slashes, allowing DOIs like `10.1101/2025.04.03.647082` to work without encoding.

---

## Slice 0 – Extension Skeleton + Bare Preprint Page ✅ COMPLETE

**Goal:** Have a stable preprint page per DOI, even without metadata or discussion.

- **Scope** (implemented)
  - Added **public route**: `/article/*doi` in `Bonfire.Web.Router.Routes` using glob pattern to capture DOIs with slashes.
  - Implemented `Bonfire.Web.Views.PreprintsDiscussionLive`:
    - Reads `doi` from params and reconstructs it from path segments.
    - Renders a minimal page: "Preprint discussions coming soon" + the DOI.
    - Sets proper navigation assigns to avoid mobile sidebar collapse.
- **User value**
  - Sciety's "Discuss this preprint" button can already deep‑link into Bonfire per DOI.
  - Routing and wiring are proven before we add complexity.
- **Acceptance** ✅
  - Visiting `/article/<doi>` renders successfully and shows the DOI.
  - Page maintains proper desktop sidebar layout.

---

## Slice 1 – DOI Entry and Validation (“Welcome to Sciety discussions”) ✅ COMPLETE

**Goal:** Support the flow where the DOI cannot be passed through and must be **entered manually**, mirroring the “Welcome to Sciety discussions” screen.

- **Scope** (implemented)
  - Added `/article` route that:
    - Shows a "Welcome to Sciety discussions"‑style page.
    - Provides a single **DOI input** with a submit button (→).
    - Real-time validation as user types (`phx-change` with debounce).
  - On submit:
    - Validates basic DOI shape (regex: `^10\.\d{4,9}\/\S+$` for bioRxiv and similar).
    - Redirects to `/article/:doi` on success using `push_navigate` (no encoding needed due to glob pattern).
    - Shows user‑friendly, localized error messages for invalid DOIs.
    - Uses flash messages for error feedback.
  - Implemented `Bonfire.Web.Views.ArticleWelcomeLive`:
    - Handles form submission and validation.
    - Maintains form state and error messages.
- **User value**
  - Even without tight integration from Sciety, users can start from Bonfire and create a preprint page from any supported DOI.
- **Acceptance** ✅
  - `/article` renders the form.
  - Valid DOI redirects to the DOI page; invalid DOI shows an error.
  - Real-time validation provides immediate feedback.

---

## Slice 2 – Preprint Schema and Persistence (Metadata Stubbed) ✅ COMPLETE

**Goal:** Back the preprint page with a **persisted `Preprint` record** keyed by DOI.

- **Scope** (implemented)
  - Created a `Preprint` schema in `lib/bonfire/preprints/preprint.ex`:
    - Uses `Needle.Pointable` with table_id `30NF1REPR1NTTAB1ENVMBER0NE`.
    - Fields: `doi` (string, unique, required), `title`, `abstract`, `authors`, `source_url`.
    - Timestamps automatically included via Needle.
    - Migration module with `migrate_preprint` macro.
  - Implemented changeset with DOI validation (regex and unique constraint).
  - Created context module `Bonfire.Preprints` with:
    - `get_or_create_preprint(doi, attrs \\ %{})`.
    - `get_preprint_by_doi(doi)`.
    - `create_preprint(attrs)`, `update_preprint/2`, `delete_preprint/1`.
  - Updated `Bonfire.Web.Views.PreprintsDiscussionLive`:
    - Calls `get_or_create_preprint/2` in `handle_params/3`.
    - Renders preprint metadata in a clean, responsive layout.
    - Shows loading state while fetching.
    - Handles errors gracefully.
  - Updated template to display title, authors, DOI, abstract, and source link.
- **User value**
  - Re‑visiting a DOI hits the same record, paving the way for discussion and richer metadata.
  - Clean, professional presentation of preprint metadata.
- **Acceptance** ✅
  - First visit to a DOI creates a `Preprint` row.
  - Subsequent visits reuse the same record.
  - Page displays preprint metadata in a user-friendly format.

---

## Slice 3 – Fetch bioRxiv Metadata on First Visit ✅ COMPLETE

**Goal:** Automatically populate preprint metadata from **bioRxiv (or a suitable API)** when a DOI is first seen.

- **Scope** (implemented)
  - Created `Bonfire.Preprints.BioRxivClient` module:
    - `fetch(doi)` returns `{:ok, %{title, authors, abstract, source_url}} | {:error, reason}`.
    - Tries bioRxiv first, falls back to medRxiv if not found.
    - Handles HTTP errors, timeouts, network issues, and invalid JSON.
    - Parses bioRxiv API's "collection" format and extracts metadata.
    - Logs all operations appropriately (info for success, warning for failures).
  - Integrated into `get_or_create_preprint/3`:
    - Added `fetch_metadata` option (default: true).
    - On create path, calls `BioRxivClient.fetch(doi)`.
    - If successful, merges fetched metadata with provided attrs.
    - If fails, creates with just DOI and logs warning.
  - Updated `PreprintsDiscussionLive`:
    - Removed stubbed metadata.
    - Detects if metadata was fetched successfully.
    - Shows info flash message if metadata fetch failed but preprint was created.
    - Loading state already in place from Slice 2.
- **User value**
  - Researchers land on a page that clearly matches the paper they meant (title, authors, abstract), not just a DOI string.
  - Graceful degradation if API is unavailable - still creates the record with DOI.
- **Acceptance** ✅
  - New DOI automatically fetches and displays metadata from bioRxiv/medRxiv.
  - If the API is unreachable, the page still renders with DOI and shows a non-blocking info message.
  - Proper error handling with logging for debugging.

---

## Slice 4 – Public Discussion Thread on the Preprint Page ✅ COMPLETE

**Goal:** Allow users to **start a public discussion directly** on the preprint page, as a simple linear thread.

- **Scope** (implemented)
  - **Reused Bonfire's existing post/activity infrastructure**:
    - Posts are treated as "replies" to the Preprint object itself
    - Uses `thread_id` = preprint.id to group all discussions
    - Leverages `Bonfire.Data.Social.Replied` for threading
    - Full federation support via ActivityPub (inherited from Bonfire.Posts)
  - **Updated PreprintsDiscussionLive**:
    - Added thread_id, reply_to_id, and thread_mode assigns
    - Configured for nested thread display
    - Shows/hides composer based on authentication state
  - **Integrated UI components**:
    - `Bonfire.UI.Social.WritePostContentLive` - Post composer for authenticated users
      - Custom prompt: "Share your thoughts about this preprint..."
      - Set to public boundary by default
      - Automatically associates posts with preprint via reply_to_id
    - `Bonfire.UI.Social.ThreadLive` - Thread display component
      - Shows all discussions in nested format
      - Real-time updates via LiveView
      - Includes all standard post features (like, boost, reply, edit, delete)
    - Login/signup prompt for anonymous users
  - All posts in this slice are **public** and federate via ActivityPub.
- **User value**
  - Fully functional **public discussion thread** per preprint
  - Familiar posting experience (same as rest of Bonfire)
  - Real-time updates, threading, and all post features
  - **Federated** - discussions can be seen/participated in from other ActivityPub servers
- **Acceptance** ✅
  - Logged‑in users can post comments about the preprint
  - Posts appear immediately in the discussion thread
  - Anonymous users see login prompt
  - Posts federate via ActivityPub
  - Full threading support with likes, boosts, replies, editing

---

## Slice 5 – “Start Public Discussion” vs “Discuss Privately”

**Goal:** Introduce the **choice screen** from the slides: public discussion vs private/group discussion entry points.

- **Scope**
  - Add `/article/:encoded_doi/discuss`:
    - Displays two options:
      - “Start a public discussion” (with explanatory copy).
      - “Discuss privately” (with explanatory copy).
  - Wire actions:
    - Public → navigates to `/article/:encoded_doi` and focuses or scrolls to the discussion section.
    - Private → for now routes to a “Coming soon” placeholder explaining planned private/group support.
  - Add a “Discuss this preprint” button from the preprint page linking to this screen.
- **User value**
  - Users see the intended model (open public vs private/group discussion) even before the private path is fully implemented.
- **Acceptance**
  - Discuss screen renders correctly.
  - Public path is fully functional; private path leads to a clear, non‑dead placeholder.

---

## Slice 6 – Private / Group‑Based Preprint Discussions

**Goal:** Let users “discuss privately” by posting the preprint into one of their **groups**, re‑using Bonfire’s group features and following the Option D flows.

- **Scope**
  - On choosing “Discuss privately”:
    - Show a **group selection** page:
      - List the user’s groups (public/private, membership count, visibility).
      - Provide a “Start a group” CTA that links to the existing group creation flow.
  - After choosing a group:
    - Show a composer:
      - Includes a small preprint summary block (title, authors, link).
      - Textarea for the user’s message.
      - Clear visibility statement, e.g.:
        - “Posts to this group are only visible to members” (private).
        - “Posts to this group are public” (public group).
  - Posting mechanics:
    - Re‑use the group post model.
    - Attach a reference to the `Preprint` so:
      - The post can link back to `/article/:encoded_doi`.
      - The preprint page can later summarise “Shared in N groups”.
- **User value**
  - Journal‑club or lab‑group‑style conversations about preprints live in appropriate groups, while still anchoring to a canonical preprint page.
- **Acceptance**
  - From a preprint page, a user can:
    - Choose “Discuss privately”.
    - Select a group.
    - Create a post that appears in that group’s feed and links back to `/article/:encoded_doi`.

---

## Slice 7 – Surfacing Group Activity on the Preprint Page (Configurable)

**Goal:** Optionally show that a preprint has been **discussed in groups** on its public page, without leaking private content.

- **Scope**
  - On the preprint page, add a small “Group activity” section:
    - Example: “This preprint has been shared in 3 groups”.
    - Optionally list **public** group names only.
    - For private groups, consider summarising (“Also shared in private groups”) without naming them.
  - Make behaviour **configurable**:
    - Feature flag to enable/disable this section entirely.
    - Option to choose whether to show public group names.
  - Never display private group post content or member lists here.
- **User value**
  - Signals where community discussion is happening and can help discovery, but respects privacy and group expectations.
- **Acceptance**
  - Preprint with group‑attached posts shows a correct summary.
  - Private group details are never exposed; tests assert this.

---

## Slice 8 – Polish, Localisation, Accessibility, and Tests

**Goal:** Bring the extension up to Bonfire’s quality bar for production usage.

- **Scope**
  - **UX polish**:
    - Loading states for metadata fetches and post submissions.
    - Clear empty states for “no discussion yet”.
  - **Localisation**:
    - Wrap all user‑facing strings with the `l` macro.
  - **Accessibility**:
    - Proper focus management between forms, errors, and discussion lists.
    - ARIA labels and semantic HTML in Surface components.
  - **Testing**:
    - LiveView tests for main flows:
      - DOI entry and validation.
      - Metadata fetch success and failure.
      - Public posting.
      - Private/group flows.
    - Context tests for `Preprint` and the bioRxiv client integration (with mocks).
- **User value**
  - Researchers and communities can rely on this feature as a stable, accessible way to discuss preprints, with room for later federation and identity enhancements.


