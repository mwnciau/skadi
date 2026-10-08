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

For more customisation, see the generated `config/initializers/skadi.rb` file ([source](lib/generators/skadi/install/templates/skadi_initializer.rb)).


## AI Disclaimer

This gem is human-written, with AI used to improve the quality of the code, corresponding to [level 3 to 4](https://www.visidata.org/blog/2026/ai/#self-assessed-ai-level-for-contributions) on the VisiData AI scale:

> **Level 3**: Human coded, bots assisted non-trivially  
> **Level 4**: Human coded, bots helped significantly

AI was used for same-line autocomplete suggestions, research and code review. Humans made all the architectural decisions, logic and the resulting code.


## Why use Skadi?

Skadi is **first party**. The data that you collect is stored on your servers and never sent to third parties.

Skadi is **privacy focused**. It was built to ensure that your users' privacy is respected.

Skadi has **fine-grained consent**. Give your users complete control over if and how they are tracked.

Skadi provides a **data dashboard**. Explore and share your website's analytics data without third party tools.

Additionally, the Skadi gem's only dependency is Rails, and makes no assumptions about how your app bundles assets. 

|  | Skadi | Ahoy | Plausible             | GA |
|---|---|---|-----------------------|---|
| First party | Yes | Yes | No                    | No |
| Privacy focused | Yes | No | Yes<sup>1</sup> | No |
| Fine-grained consent | Yes | No | No                    | No |
| Data dashboard | Yes | No | Yes                   | Yes |

<sup><sup>1</sup>Plausible's automatic use of anonymity sets without the ability to withdraw consent may not be compliant with some privacy laws.</sup>


## Compliance

Skadi respects users' privacy without any additional configuration. This means that Skadi will not store any personal data or track individual users without explicit consent.

> [!NOTE]
> It is your responsibility to comply with any applicable privacy laws. Skadi does not provide any legal advice as to the compliance of your use of Skadi.


### Cookie tracking

The __skadi_id__ analytics cookie is used to store a unique identifier for a user. This identifier is used to track the user across multiple visits to the site. This cookie is only set after the user provides consent:

```
# In a controller
skadi.cookie_consent!(true)

// On the front end
window.skadi.consent({cookie: true})
```

When a user withdraws consent for cookies, the tracking token is discarded and all existing data can no longer be linked to that user. The user's current visit is converted into an anonymity set, if they have provided consent.

```
# In a controller
skadi.cookie_consent!(false)

// On the front end
window.skadi.consent({cookie: false})
```


### Anonymity set tracking

Some DPAs provide exceptions that allow for limited tracking of users before they consent, provided that the data is aggregated within a short time-frame. For example, the [Statistical Purposes exception](https://ico.org.uk/for-organisations/direct-marketing-and-privacy-and-electronic-communications/guidance-on-the-use-of-storage-and-access-technologies/what-are-the-exceptions/#statistical) for the UK GDPR.

Skadi allows you to enable the use of pseudonymous "anonymity sets" that can track a user's visit across multiple pages throughout a day:

```ruby
Skadi.configure do |config|
  config.use_anonymity_sets = true
end
```

This anonymity set is calculated using a hash of the User's IP Address, their User Agent, and a random value called a pepper.

```
anonymity_set = hash(ip_address + user_agent + pepper)
```

Although the resulting token contains no personal information, it can still be used to track users, so it is considered pseudonymous rather than truly anonymous, and thus still subject to privacy laws. Once the pepper has been discarded, the anonymity set can no longer be used to identify an individual; the pepper is rotated and discarded daily, making the data collected fully anonymous after a day.

Some privacy laws also require that users be given the option to opt-out of anonymisation-set tracking:

```
# In a controller
skadi.anonymity_set_consent!(false)

// On the front end
window.skadi.consent({anonymity_set: false})
```

This will remove the anonymity set token from the database for the current and previous visits, and will set the necessary `skadi_anonymity_set` cookie to keep track of the user's consent.

Skadi will still collect view, event and demographic data for these users, but they will not be linked to an individual, and no personal information will be stored.


### User tracking

Skadi can be configured to track visits using the logged-in user's ID. The user's visits will be linked to the user model once consent has been granted:
```
# In a controller
skadi.user_consent!(true)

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
```
# In a controller
skadi.user_consent!(false)

// On the front end
window.skadi.consent({user: false})
```


## API

### skadi.event

Creates a new event and optionally links it to the current view and visit.

```
# In a controller
skadi.event(name, properties = {}, sensitive: false)


// On the front end
window.skadi.event(name, properties = {}, sensitive = false)
```

| Parameter  | Type    | Description                                                                                                                                                                      |
|------------|---------|----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| name       | string  | The name of the event.                                                                                                                                                           |
| properties | hash    | Optional. A string-keyed hash containing arbitrary data to be linked with the event.                                                                                             |
| sensitive  | boolean | Optional. Whether the event contains sensitive data. Events marked as sensitive will not be linked to a view or visit, isolating the sensitive data. |


### skadi.demographic

Increments a demographic bucket for a given name and value.

```
# In a controller
skadi.demographic(name, value, action_specific: false)


// On the front end
window.skadi.demographic(name, value, actionSpecific = false)
```

| Parameter       | Type    | Description                                                                                                                          |
|-----------------|---------|--------------------------------------------------------------------------------------------------------------------------------------|
| name            | string  | The name of the demographic.                                                                                                         |
| value           | string  | The value bucket for the demographic.                                                                                                |
| action_specific | boolean | Optional. Whether the demographic should be scoped to the current action, e.g. FCP for a page, or unscoped, e.g. the user's browser. |

## Configuration

> **Todo:**  
> add configuration details




## Todo

* Document how to redact the current view path if it contains PII, e.g. paths like `/password-reset/<private token>`
* Document sequential events can still be re-derived based on `id`
* Document cache storage/TTL requirements or supply a job to clear the cache