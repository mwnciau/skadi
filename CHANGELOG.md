## 1.0.0 [2026-12-04]
- Add multiple dashboards: `/skadi` lists the dashboards, and users with edit permission can create, rename, describe and delete them
- Reject dashboard saves based on an outdated version, so editors can't overwrite each other's changes. Saves are now debounced and sent one at a time.
- Add `dashboard_database` configuration option to run dashboard queries on a separate (e.g. read-only) connection
- Add `dashboard_forbidden_method` configuration option, e.g. to redirect forbidden users to a login page
- Add `tracking_rate_limit` and `tracking_rate_limit_period` configuration options, and raise the default rate limit to 200 requests per minute
- Add `ControllerDelegate#consent` to match the frontend API
- Allow consent to be updated on pages without a tracked view, including `do_not_track` pages
- Fix user consent not applying immediately
- Fix dashboard visit datasets not including visits with users
- Fix dashboard validator crashing on some malformed configurations
- Fix model configuration resetting when code is reloaded (e.g. in development)
- Remove `(.:format)` from tracked URIs
- Tracking script: split into separate view and visit scripts, with the visit script only loaded for new visits
- Tracking script: fix loading with Turbo
- Tracking script: read tag data from a meta tag
- Tracking script: fix beacons being sent on `do_not_track` pages
- Tracking script: ignore non-boolean values passed to `skadi.consent`
- Tracking script: round timings up to the next 100ms
- Tracking script: add the sensitive event parameter
- Development: add system tests
- Development: remove the appraisal gem and rework the testall script

## 0.4.0.beta.6 [2026-09-29]
- Remove restrictions on SQL for table datasets

## 0.4.0.beta.5 [2026-09-21]
- Fix inconsistent ordering of SQL datasets
- Add CI
- Change development and testing environments to use Rails edge

## 0.4.0.beta.4 [2026-09-03]
- Add initializer to install script
- Change migration generator to detect the Rails database engine from config
- Use :jsonb data type for SQLite 3.45.0+

## 0.4.0.beta.3 [2026-09-01]
- Add "Traffic type" demographic to count bot vs human traffic
- Change demographic names to be more consistent
- Fix dashboard association filters not displaying when no other filters are visible

## 0.4.0.beta.2 [2026-08-27]
- Remove server host from referrer and exit page URLs
- Update dashboard datasets to allow belongs_to joining, and remove chart level filters

## 0.4.0.beta.1 [2026-08-19]
- Add the dashboard
- Breaking: single consent and opt-out changed to more granular consent
- Breaking: user_method configuration option changed to user_controller_method
- DB: skadi_views.referrer removed
- DB: skadi_visits.cookies_enabled added to track cookie consent for visits
- DB: added additional indexes
- DB: added skadi_dashboards table
- Tracking script: fix requests not being queued
- Tracking script: fix FCP not being recorded in Chrome
- Tracking script: LCP now sent on page_hide instead of after a delay
- Refactor asset controller to use ActionController::Metal
- Fix skadi_tag crashing without a view
- Development: migrated from standard to rubocop-rails-omakase plus customisations
- Development: added biome and svelte-check to the front end

## 0.3.0 [2026-06-24]
- Add user agent parser for browser, engine and operating system detection
- Add bot detection with a configurable `track_bots` option to exclude crawler traffic (bot tracking is disabled by default in production)
- Record browser, engine and operating system demographics automatically for new visits
- Refactor tracking into a `ControllerDelegate`, with cookie handling consolidated in a new `CookieManager`
- Generate a fresh tracking token on consent so visitors sharing an IP and user agent are no longer linked
- Ensure analytics failures can never interrupt the host application's requests
- Harden referrer and exit-page URL redaction against malformed input, with a configurable length limit
- Validate the cache store used for anonymity sets, warning or disabling when it is unsupported
- Renew cookies on every request
- Expand unit and integration test coverage

## 0.2.0 [2026-06-13]
- Various security fixes
- Change defaults to be more privacy focused
- Fix views not being associated with visits
- Change skadi_tag default to :inline
- Add rate limiting
- Add minimum supported versions for Ruby (3.3) and Rails (7.2)
- Add additional details to readme

## 0.1.0 [2026-06-07]
- Scaffold gem
- Add tracking controller
- Add tracking front-end script
