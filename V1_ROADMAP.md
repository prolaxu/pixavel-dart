# FlutterPHP v1 Production Roadmap

> **Canonical copy:** [`flutter-php-api/docs/V1_ROADMAP.md`](../flutter-php-api/docs/V1_ROADMAP.md)  
> Edit either file; keep both in sync when updating checklist items.

Track parity and production readiness for the **PHP UIBuilder** and **Flutter renderer**.

**Last updated:** 2026-06-12

---

## How to use (Claude Code / Cursor)

1. Work phase-by-phase (start with **Phase 1**).
2. Mark `[x]` when complete.
3. After each batch:
   ```bash
   cd flutter-php-api && php artisan test && php artisan ui:generate-structure
   cd flutter_php_renderer && flutter test
   ```

---

## Definition of v1 production ready

- [ ] New API-driven app shippable with **zero new Dart widgets**
- [ ] All Phase 1 items done
- [ ] Unknown JSON types show debug error, not blank UI
- [ ] HTTPS + secure tokens + release builds

---

## Phase 1 — Production kit (~2 weeks)

- [ ] `flutter_secure_storage` for auth token (`auth_session.dart`)
- [ ] HTTPS apiBaseUrl; no localhost in prod manifest
- [ ] Flutter flavors (dev remote JSON / prod bundled)
- [ ] HTTP timeouts on all API calls
- [ ] TextInput: required, keyboardType
- [ ] Disable submit when cart empty / invalid form
- [ ] DynamicButton loading during apiCall
- [ ] Unknown widget type → debug error widget
- [ ] Persist cart store locally
- [ ] Release signing (Android/iOS)
- [ ] Payment: gateway or COD-only doc

---

## Phase 2 — Component parity (~2 weeks)

- [ ] Loader
- [ ] ErrorView
- [ ] EmptyState
- [ ] InfiniteScrollList
- [ ] DynamicForm
- [ ] Modal + showModal action
- [ ] Badge dynamic labels
- [ ] Fix double Scaffold + bottomNav

---

## Phase 3 — Architecture (~2 weeks)

- [ ] Global stores in manifest
- [ ] Single shared bottomNav
- [ ] API path convention
- [ ] Addresses screen
- [ ] Reviews UI
- [ ] Cart qty controls
- [ ] Wishlist count sync

---

## Phase 4 — Native & realtime (~3 weeks)

- [ ] FCM push
- [ ] Pusher/Reverb
- [ ] Camera / image picker
- [ ] Share, geolocation, storage

---

## Phase 5 — Quality & DX (~2 weeks)

- [ ] Flutter integration tests
- [ ] CI parity gate (PHP component → Flutter handler)
- [ ] Update docs/overview.md
- [ ] `php artisan ui:new-app`

---

## Done (ShopHub sprint)

- [x] Auth (Sanctum, requiresAuth, AuthGuard)
- [x] Orders (server pricing, validation, detail route)
- [x] Cart totals (tax, shipping, grandTotal)
- [x] Search + category filters + query hydration
- [x] Config URL fallback
- [x] RemoteList errors + retry

---

See **[full roadmap with parity tables](../flutter-php-api/docs/V1_ROADMAP.md)** for component/action matrix and file paths.
