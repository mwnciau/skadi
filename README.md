# Skadi

First-party, privacy-by-default analytics for Rails.

Skadi adds flexible and lightweight first-party analytics and a data dashboard to your Rails application. Track page views and events, perform A/B testing and more, giving you everything you need to improve your website.

Skadi is privacy-by-default, which means it respects users' privacy without any additional configuration. It gives you the power to be compliant with privacy laws*, while still collecting useful usage data about your site.

_* See [compliance section](#compliance)_

> [!NOTE]
> This is a human-written project with limited AI assistance. See the [AI Disclaimer](#ai-disclaimer) for details.


## Dependencies

This gem requires Rails >= 7.2 and Ruby >= 3.3.

This gem has no dependencies on other packages when installed as a gem.


## Quick start

Install the gem:

```shell
bundle add skadi
```

Generate and run the Skadi initialiser and database migration:

```shell
rails generate skadi:install
rails db:migrate
```

Add Skadi to your application controller:

```ruby
class ApplicationController
  include Skadi::Analytics
end
```

Add Skadi to your routes:

```ruby
mount Skadi::Engine => "/skadi"
```

Add the Skadi tracking tag to your layout:

```erb
<%= skadi_tag %>
```

All controller actions will now be automatically tracked and verified. Start tracking your own data and consent from the front end or your controllers:

```ruby
# Inside a Rails controller:
def show
  # Record events with arbitrary data
  skadi.event("event name", {some: "property"})

  # Record counts of sensitive data in aggregated buckets, not linked to other data
  skadi.demographic("nationality", "British")

  # Enable/disable tracking sessions using cookies
  skadi.cookie_consent!(true)

  # Enable/disable tracking sessions by anonymity sets (a daily hash of IP/User Agent)
  skadi.anonymity_set_consent!(false)

  # Enable/disable tracking sessions by user id
  skadi.user_consent!(true)
end
```

```javascript
// Or on the front end:
window.skadi.event("event name", {some: "property"})
window.skadi.demographic("nationality", "British")

// Consent is only changed if the key/value pair is specified in the hash
window.skadi.consent({
  cookie: true,
  anonymity_set: false,
  user: true,
})
```

To explore the data, enable the [dashboard](#dashboard). For more customisation, see the generated `config/initializers/skadi.rb` file ([source](lib/generators/skadi/install/templates/skadi_initializer.rb)).


## AI Disclaimer

This gem is primarily human-written, with AI used to improve the quality of the code, corresponding to [level 3 to 4](https://www.visidata.org/blog/2026/ai/#self-assessed-ai-level-for-contributions) on the VisiData AI scale. Limited AI code generation is also used, corresponding to level 5; for example, to write boilerplate or test code which is then refactored by hand.

> **Level 3**: Human coded, bots assisted non-trivially  
> **Level 4**: Human coded, bots helped significantly  
> **Level 5**: Bots coded, human understands completely

AI is used for same-line autocomplete suggestions, research, code review and limited code generation. Humans make all the architectural decisions, and review and take responsibility for all resulting code.


## Why use Skadi?

Skadi is **first party**. The data that you collect is stored on your servers and never sent to third parties.

Skadi is **privacy focused**. It was built to ensure that your users' privacy is respected.

Skadi has **cookie tracking opt-in**. Tracking cookies are only set once a user consents, so you still get accurate return-visit data from those who opt in.

Skadi provides a **data dashboard**. Explore and share your website's analytics data without third party tools.

Additionally, the Skadi gem's only dependency is Rails, and makes no assumptions about how your app bundles assets.

|                        | Skadi | Ahoy                | Plausible      | GA  |
|------------------------|-------|---------------------|----------------|-----|
| First party            | Yes   | Yes                 | No             | No  |
| Privacy focused        | Yes   | Partial<sup>1</sup> | Yes            | No  |
| Cookie tracking opt-in | Yes   | No<sup>2</sup>      | No<sup>3</sup> | Yes |
| Data dashboard         | Yes   | No                  | Yes            | Yes |

<sup>1</sup>Ahoy in cookieless mode derives a visitor token from a [hash of IP address and user agent](https://github.com/ankane/ahoy/blob/f441707688dfde0ac77ae2494982926cebcec7c8/lib/ahoy/tracker.rb#L251), with no salt and no rotation, so visitors can be linked indefinitely. This may not be compliant with some privacy laws.<br>
<sup>2</sup>Ahoy has no built-in per-user consent mechanism.<br>
<sup>3</sup>Plausible is cookieless by design and has no option to set tracking cookies.

Last updated October 2026.


## Compliance

Skadi respects users' privacy without any additional configuration. This means that Skadi, by default, will not store any personal data or track individual users without explicit consent.

> [!NOTE]
> It is your responsibility to comply with any applicable privacy laws. Skadi does not provide any legal advice as to the compliance of your use of Skadi.


### Cookie tracking

The __skadi_id__ analytics cookie is used to store a unique identifier for a user. This identifier is used to track the user across multiple visits to the site. This cookie is only set after the user provides consent:

```ruby
# In a controller action
skadi.cookie_consent!(true)
```
```javascript
// On the front end
window.skadi.consent({cookie: true})
```

When a user withdraws consent for cookies, the tracking token is discarded and all existing data can no longer be linked to that user. The user's current visit is converted into an anonymity set, if anonymity set tracking is enabled for them.

```ruby
# In a controller action
skadi.cookie_consent!(false)
```
```javascript
// On the front end
window.skadi.consent({cookie: false})
```


### Anonymity set tracking

Some DPAs provide exceptions that allow for limited tracking of users before they consent, provided that the data is aggregated within a short time-frame. For example, the [Statistical Purposes exception](https://ico.org.uk/for-organisations/direct-marketing-and-privacy-and-electronic-communications/guidance-on-the-use-of-storage-and-access-technologies/what-are-the-exceptions/#statistical) for the UK GDPR.

Skadi allows the use of pseudonymous "anonymity sets" that can track a user's visit across multiple pages throughout a day. These are disabled by default, but you can enable them for all users by configuration; users are still able to opt out using the consent API.

```ruby
Skadi.configure do |config|
  config.use_anonymity_sets = true
end
```

This anonymity set is calculated using a hash of the User's IP Address, their User Agent and a random value called a pepper.

```
anonymity_set = hash(ip_address + user_agent + pepper)
```

Although the resulting token contains no personal information, it can still be used to track users, so it is considered pseudonymous rather than truly anonymous, and thus still subject to privacy laws. Once the pepper has been discarded, the anonymity set can no longer be used to identify an individual; the pepper is rotated and discarded daily, making the data collected fully anonymous after a day; the lifetime and reset hour of the pepper can be changed by [configuration](lib/skadi/configuration.rb).

Some privacy laws (e.g. [the UK ICO's 'simple and free' means to object]) also require that users be given the option to opt-out of anonymisation-set tracking:

```ruby
# In a controller action
skadi.anonymity_set_consent!(false)
```
```javascript
// On the front end
window.skadi.consent({anonymity_set: false})
```

This will remove the anonymity set token from the database for the current and previous visits, and will set the necessary `skadi_anonymity_set` cookie to keep track of the user's consent.

Skadi will still collect view, event and demographic data for these users, but they will not be linked to an individual, and no personal information will be stored.


### User tracking

Skadi can be configured to track visits using the logged-in user's ID. The user's visits will be linked to the user model once consent has been granted:

```ruby
# In a controller action
skadi.user_consent!(true)
```
```javascript
// On the front end
window.skadi.consent({user: true})
```

When the `track_users` configuration option is enabled, Skadi will automatically start tracking visits using the user's ID. You should only enable this if you already have consent to track _all users_.

```ruby
Skadi.configure do |config|
  config.track_users = true
end
```

User tracking consent can be revoked, even when `track_users` is enabled. On revocation, the current user's id is removed from the current visit and all existing visits in the database:

```ruby
# In a controller action
skadi.user_consent!(false)
```
```javascript
// On the front end
window.skadi.consent({user: false})
```

The user's consent is stored in the necessary `skadi_track_user` cookie.


### Cookie summary

Skadi sets the following cookies. Each has a lifetime of one year, renewed on each visit.

| Cookie              | Value  | Type      | Description                                                                                                                                             |
|---------------------|--------|-----------|---------------------------------------------------------------------------------------------------------------------------------------------------------|
| skadi_id            | uuid   | Analytics | Set to a unique UUID when the user consents to cookie tracking. If omitted, their preference is assumed to be not tracked by cookies.                   |
| skadi_anonymity_set | 1 or 0 | Necessary | Stores the user's consent preference to track them by anonymity set. If omitted, their preference defaults to `Skadi.configuration.use_anonymity_sets`. |
| skadi_track_user    | 1 or 0 | Necessary | Stores the user's consent preference to track them by their user id. If omitted, their preference defaults to `Skadi.configuration.track_users`.        |


## API

### skadi.visit

In a controller, `skadi.visit` accesses the current visit model. `skadi.new_visit?` is true when the visit has been created in the current request. Note that `skadi.visit` can sometimes be `nil` if there is no tracking method, no UTM parameters and no external referrer.

#### Visit schema

| Field                                                                   | Type        | Description                                                                                                                                                                                                                                         |
|-------------------------------------------------------------------------|-------------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| visit_token                                                             | uuid        | A unique UUID for this visit, sent to the frontend to identify this visit.                                                                                                                                                                          |
| tracking_token                                                          | uuid        | A UUID tracking the user across multiple visits: if cookies_enabled is true, then this will be the token stored in the user's cookie. Otherwise, it will either be the anonymity set UUID or NULL if the user isn't tracked across multiple visits. |
| user_id                                                                 | foreign key | The ID of the authenticated user, if they have consented.                                                                                                                                                                                           |
| referrer                                                                | string      | The HTTP_REFERER of the user's first request. Note that URL parameters are removed unless whitelisted.                                                                                                                                              |
| landing_page                                                            | string      | The URL of the first page the user lands on.                                                                                                                                                                                                        |
| utm_source<br/>utm_medium<br/>utm_term<br/>utm_content<br/>utm_campaign | string      | The UTM query parameters sent on the user's first request.                                                                                                                                                                                          |
| verified                                                                | boolean     | Whether at least one view has been verified (that is, a second factor beacon from the frontend has been received).                                                                                                                                  |
| cookies_enabled                                                         | boolean     | Whether the user has consented to cookie tracking.                                                                                                                                                                                                  |



### skadi.view

In a controller, `skadi.view` accesses the current view model. Unlike visits, `skadi.view` will always return a model unless tracking is disabled for the action. Any changes you make to the view will be saved after the action completes.

When performing A/B testing, the version of the view can be set in the controller:

```ruby
# In a controller action
skadi.view.version = "A"
```

If the current view's path has sensitive information, e.g. a password reset link with a token, the path can be overwritten. This redacts the view only; the visit's `landing_page` and view's `exit_page` can still contain the full path.

```ruby
# In a controller action
skadi.view.path = "/password-reset/<redacted>"
```

#### View schema

| Field        | Type        | Description                                                                                                                                 |
|--------------|-------------|---------------------------------------------------------------------------------------------------------------------------------------------|
| visit_id     | foreign key | The visit this view is linked to.                                                                                                           |
| view_token   | string      | A unique UUID for this view, sent to the frontend to identify this view.                                                                    |
| controller   | string      | The name of the controller processing the request.                                                                                          |
| action       | string      | The name of the action in the controller.                                                                                                   |
| verb         | string      | The HTTP verb of the request (GET, POST, etc.).                                                                                             |
| path         | string      | The request's path. Always starts with a leading slash unless `Skadi.configuration.store_domain_in_views` is enabled.                       |
| query_params | json        | The query parameters passed with the request. Note that this is passed through the query parameter whitelist, if enabled.                   |
| exit_page    | string      | The last link the user clicked on in the page.                                                                                              |
| verified     | boolean     | Whether Skadi has received a confirmation from the frontend for this view. This can help rule out some views from bots or prefetched links. |
| version      | string      | Placeholder for a version string for the view, which can be used for A/B testing.                                                           |


### skadi.event

Creates a new event and optionally links it to the current view and visit.

```ruby
# In a controller action
skadi.event(name, properties = {}, sensitive: false)
```
```javascript
// On the front end
window.skadi.event(name, properties = {}, sensitive = false)
```

| Parameter  | Type    | Description                                                                                                                                                                                |
|------------|---------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| name       | string  | The name of the event.                                                                                                                                                                     |
| properties | hash    | Optional. A string-keyed hash containing arbitrary data to be linked with the event.                                                                                                       |
| sensitive  | boolean | Optional. Whether the event contains sensitive data. Events marked as sensitive will not be linked to a view or visit, and their created at timestamp will be set to the start of the day. |

#### Event schema

| Field      | Type        | Description                                                                    |
|------------|-------------|--------------------------------------------------------------------------------|
| visit_id   | foreign key | The visit this event is linked to. Null if this event was marked as sensitive. |
| view_id    | foreign key | The view this event is linked to. Null if this event was marked as sensitive.   |
| name       | string      | The name given to the event                                                    |
| properties | json        | Additional data attached to the event                                          |


### skadi.demographic

Increments a demographic bucket for a given name and value.

```ruby
# In a controller action
skadi.demographic(name, value, action_specific: false)
```
```javascript
// On the front end
window.skadi.demographic(name, value, actionSpecific = false)
```

| Parameter       | Type    | Description                                                                                                                          |
|-----------------|---------|--------------------------------------------------------------------------------------------------------------------------------------|
| name            | string  | The name of the demographic.                                                                                                         |
| value           | string  | The value bucket for the demographic.                                                                                                |
| action_specific | boolean | Optional. Whether the demographic should be scoped to the current action, e.g. FCP for a page, or unscoped, e.g. the user's browser. |

#### Demographic schema

| Field       | Type    | Description                                                                                                                                                           |
|-------------|---------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| uri         | string  | The URI of the page this demographic is for. If an empty string, this demographic is global and not linked to a page. Uses Rails' `request.route_uri_pattern` method. |
| name        | string  | The name of the demographic.                                                                                                                                          |
| value       | string  | The value bucket for the demographic.                                                                                                                                 |
| recorded_on | date    | The date this demographic was created or incremented on.                                                                                                              |
| count       | integer | The number of times this name and value was seen.                                                                                                                     |


### skadi.consent

Sets the consent preferences for the user.

```ruby
# In a controller action
skadi.consent(cookie: true, anonymity_set: false, user: true)
```
```javascript
// On the front end
window.skadi.consent({cookie: true, anonymity_set: false, user: true})
```

| Parameter     | Type    | Description                                                                                                                                |
|---------------|---------|--------------------------------------------------------------------------------------------------------------------------------------------|
| anonymity_set | boolean | Optional. Sets the user's preference for tracking by anonymity set. When revoked, anonymises all visits using their current anonymity set. |
| cookie        | boolean | Optional. Sets the user's preference for tracking by cookies. When revoked, deletes the `skadi_id` cookie.                                 |
| user          | boolean | Optional. Sets the user's preference for tracking by their user account. When revoked, de-links all visits from their user account.        |

#### Consent schema

Consent is stored in the `skadi_visits` table as follows:

| Consent       | SQL                                                                                |
|---------------|------------------------------------------------------------------------------------|
| cookie        | `skadi_visits.cookies_enabled = true`                                              |
| anonymity_set | `skadi_visits.tracking_token IS NOT NULL AND skadi_visits.cookies_enabled = false` |
| user          | `skadi_visits.user_id IS NOT NULL`                                                 |


## Dashboard

Skadi includes dashboards for exploring the data it collects. The root of the mounted engine lists every dashboard, so with the default setup the list can be found at `/skadi` and each dashboard at `/skadi/:id`.


### Permissions

The dashboard is disabled until you tell Skadi how to authorise users. Each option names a method on your `ApplicationController` that returns `true` or `false` for the current request. The dashboard controller inherits from your `ApplicationController`, so these methods can use anything available there.

```ruby
Skadi.configure do |config|
  # Required: whether the current user can view the dashboard
  config.dashboard_view_controller_method = :skadi_dashboard_can_view

  # Whether the current user can create, edit and delete dashboards, tabs, charts and datasets
  config.dashboard_edit_controller_method = :skadi_dashboard_can_edit

  # Whether the current user can write raw SQL datasets. See "Restricting dashboard SQL" below
  config.dashboard_dangerously_use_sql_controller_method = :skadi_dashboard_can_use_sql

  # Called instead of responding with 403 Forbidden, e.g. to redirect to a login page
  config.dashboard_forbidden_method = :redirect_to_login
end
```


### Building charts

A dashboard consists of multiple tabs. Each tab has a default date range and a list of charts, and each chart has one or more datasets. Users with edit permission can add, edit, duplicate, reorder and delete charts, and changes are saved automatically.

A chart is a line chart, a bar chart or a table. Line and bar charts plot a time series by day, week or month, or a single total. Tables list rows, ten per page.

A dataset is built from one of Skadi's tables (visits, views, events or demographics) or a [custom table](#custom-fields-and-tables):

| Option        | Description                                                                                                                                                      |
|---------------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Count by      | What to count, e.g. visits or unique visitors.                                                                                                                   |
| Split by      | Fields to break the count down by, giving one line or bar per value. |
| Filters       | Conditions on the table's fields, such as `path = /pricing` or `utm_source not empty`.                                                                           |
| Linked tables | Views can be split and filtered by their visit, and events by their view and visit. A linked table can be marked as required to exclude rows without one.          |
| Fields        | For tables, which fields to show.                                                                                                                                |

Two further dataset types build on the others:

* **Percentage** divides one dataset in the chart by another, e.g. checkouts as a percentage of visits.
* **SQL** runs a raw query, for users with SQL permission. For line and bar charts it must return `date`, `split` and `count` columns; for tables it can return anything.

Any chart can be switched to show its data as a table instead.


### Custom fields and tables

Event properties can be exposed as fields with `dashboard_custom_event_fields`, so they can be filtered and split like any other field:

```ruby
config.dashboard_custom_event_fields = {
  plan: { type: :one_of, options: %w[free pro], filter: true, split: true, sql: "properties->>'plan'" },
}
```

Your own tables can be added as datasets with `dashboard_custom_schema`. See the generated initializer for the full format of both options.


### Restricting dashboard SQL

Users granted `dashboard_dangerously_use_sql_controller_method` can run arbitrary SQL from the dashboard, with some limited restrictions to prevent modifying data. By default this runs on your application's database connection. To restrict it, add a second entry to `config/database.yml` that connects to the same database as a read-only database user (see the Rails guide on [multiple databases](https://guides.rubyonrails.org/active_record_multiple_databases.html)), and tell Skadi to run dashboard queries on it:

```ruby
Skadi.configure do |config|
  config.dashboard_database = :skadi_readonly
end
```


## Configuration

See the [default initializer](lib/generators/skadi/install/templates/skadi_initializer.rb) or Skadi's [Configuration class](lib/skadi/configuration.rb) for all options and their defaults.


## Limitations

* Events marked sensitive are not linked to a view or visit, and their timestamp is set to the start of the day. However, they still use sequential ids, so their position relative to other events can reveal roughly when they were created, especially if a sensitive and non-sensitive event are created in the same request.
* The daily pepper used for anonymity sets is stored in `Rails.cache` and discarded when it expires. A shared store (SolidCache, Redis or Memcached) is required. NullStore disables anonymity sets, and MemoryStore breaks the grouping when Rails runs across multiple processes or servers. Skadi logs a warning at boot in both cases.
* The tracking endpoint is rate limited per IP address (200 requests per minute by default, see `tracking_rate_limit` in the [configuration](lib/skadi/configuration.rb)). The counter is also stored in `Rails.cache`, so NullStore disables the limit and MemoryStore counts each process separately. Each page view sends at least two requests, so sites with many users behind one IP address may need a higher limit.


[the UK ICO's 'simple and free' means to object]: https://ico.org.uk/for-organisations/direct-marketing-and-privacy-and-electronic-communications/guidance-on-the-use-of-storage-and-access-technologies/what-are-the-exceptions/#statistical
