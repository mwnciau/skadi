#!/bin/bash
set -e

if [ -z "$DOCKER_COMPOSE_COMMAND" ]
then
    DOCKER_COMPOSE_COMMAND="docker compose"
fi

export CURRENT_UID=$(id -u)
export CURRENT_GID=$(id -g)

if [ -z "$1" ]
then
    echo "Usage:"
    echo "./do run [command] - run a command"
    echo "./do rake:dev [task] - run a rake task with RAILS_ENV=development"
    echo "./do rake:test [task] - run a rake task with RAILS_ENV=test"
    echo "./do publish - build the gem into pkg/ and check it before pushing"
    exit 1
fi

if [ "$1" == "build" ] || [ "$1" == "b" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} build
    ${DOCKER_COMPOSE_COMMAND} build
    exit 0
fi

if [ "$1" == "up" ] || [ "$1" == "u" ]
then
    if [ -f test/dummy/tmp/pids/server.pid ]
    then
      echo "Removing the existing server PID file"
      rm test/dummy/tmp/pids/server.pid
    fi

    echo Running: ${DOCKER_COMPOSE_COMMAND} up -d --remove-orphans
    ${DOCKER_COMPOSE_COMMAND} up -d --remove-orphans
    exit 0
fi

if [ "$1" == "down" ] || [ "$1" == "d" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} down "${@:2}"
    ${DOCKER_COMPOSE_COMMAND} down "${@:2}"
    exit 0
fi

if [ "$1" == "restart" ] || [ "$1" == "rs" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} restart "${@:2}"
    ${DOCKER_COMPOSE_COMMAND} restart "${@:2}"
    exit 0
fi

if [ "$1" == "run" ] || [ "$1" == "r" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby ${@:2}
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby "${@:2}"
    exit 0
fi

if [ "$1" == "rake" ] || [ "$1" == "rk" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby rake ${@:2}
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby rake "${@:2}"
    exit 0
fi

if [ "$1" == "rake:dev" ] || [ "$1" == "rk:dev" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm -e RAILS_ENV=development ruby rake ${@:2}
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm -e RAILS_ENV=development ruby rake "${@:2}"
    exit 0
fi

if [ "$1" == "rake:test" ] || [ "$1" == "rk:test" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm -e RAILS_ENV=test ruby rake ${@:2}
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm -e RAILS_ENV=test ruby rake "${@:2}"
    exit 0
fi

if [ "$1" == "dummy:start" ] || [ "$1" == "ds" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm -p 3000:3000 ruby test/dummy/bin/dev ${@:2}
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm -p 3000:3000 ruby test/dummy/bin/dev "${@:2}"
    exit 0
fi

if [ "$1" == "dummy:rails" ] || [ "$1" == "dr" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby test/dummy/bin/rails ${@:2}
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby test/dummy/bin/rails "${@:2}"
    exit 0
fi

if [ "$1" == "npm" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm node npm ${@:2}
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm node npm "${@:2}"
    exit 0
fi

if [ "$1" == "npx" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm node npx ${@:2}
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm node npx "${@:2}"
    exit 0
fi

if [ "$1" == "cs" ] || [ "$1" == "c" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby rubocop "${@:2}"
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby rubocop "${@:2}"
    exit 0
fi

if [ "$1" == "cs:fix" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby rubocop --autocorrect "${@:2}"
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby rubocop --autocorrect "${@:2}"
    exit 0
fi

if [ "$1" == "js" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm node npm run cs ${@:2}
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm node npm run cs "${@:2}"
    exit 0
fi

if [ "$1" == "js:fix" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm node npx biome check --write ${@:2}
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm node npx biome check --write "${@:2}"
    exit 0
fi

if [ "$1" == "test" ] || [ "$1" == "t" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby rake test "${@:2}"
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby rake test "${@:2}"
    exit 0
fi

if [ "$1" == "test:system" ] || [ "$1" == "ts" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby rake test:system "${@:2}"
    ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm ruby rake test:system "${@:2}"
    exit 0
fi

if [ "$1" == "testall" ] || [ "$1" == "ta" ]
then
  # Ctrl-C doesn't reach the process inside the container, and would otherwise move the loop on to the next
  # run. Containers are labelled so the trap can remove them and exit. `docker rm -f` is used rather than
  # `docker kill` so the volumes are no longer in use when they are removed.
  trap 'echo; echo "Stopping test containers"; docker rm -f $(docker ps -q --filter label=skadi-testall) >/dev/null 2>&1; for ruby in 3.3 3.4 4.0; do docker volume rm "skadi-gems-$ruby" >/dev/null 2>&1; done; exit 130' INT TERM

  # Each run's output is written to a log file on the host so failures can be inspected
  mkdir -p tmp/testall
  rm -f tmp/testall/*.log
  for ruby in 3.3 3.4 4.0
  do
    for rails in 7.2 8.0 8.1 edge
    do
      log="tmp/testall/ruby-$ruby-rails-$rails.log"
      echo "Running test suite against Ruby $ruby / Rails $rails"
      docker run --rm --label skadi-testall \
        -v "$(pwd)":/src:ro \
        -v "skadi-gems-$ruby":/usr/local/bundle \
        -e RAILS_VERSION=$rails \
        ruby:$ruby \
        bash -c "cp -r /src /app && cd /app && bundle install --quiet && bundle exec rake test" \
        > "$log" 2>&1 \
        && echo "  pass" || { echo "  FAIL (full output in $log)"; }
    done

    # The gem cache volumes are shared by the Rails runs for one Ruby version, then deleted to free disk space
    docker volume rm "skadi-gems-$ruby" >/dev/null 2>&1
  done
  exit 0
fi

if [ "$1" == "publish" ]
then
  version=$(sed -n 's/^ *VERSION = "\(.*\)"$/\1/p' lib/skadi/version.rb)
  gem_file="pkg/skadi-$version.gem"

  fail() {
    echo "  FAIL: $1"
    exit 1
  }

  echo "Checking skadi $version"

  # gem build packages the working-tree contents of the files git tracks, so uncommitted changes would be published
  if [ -n "$(git status --porcelain -- app config lib CHANGELOG.md LICENSE.md README.md skadi.gemspec)" ]
  then
    fail "there are uncommitted changes to files that are packaged in the gem"
  fi
  echo "  pass: no uncommitted changes to packaged files"

  if ! head -n 1 CHANGELOG.md | grep -Eq "^## ${version//./\\.} \[[0-9]{4}-[0-9]{2}-[0-9]{2}\]$"
  then
    fail "the first CHANGELOG.md heading should be \"## $version [YYYY-MM-DD]\", got \"$(head -n 1 CHANGELOG.md)\""
  fi
  echo "  pass: CHANGELOG.md is headed with $version and a release date"

  echo "Rebuilding the frontend assets"
  ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm node npm run build >/dev/null
  if [ -n "$(git status --porcelain -- app/assets/builds)" ]
  then
    fail "the committed assets in app/assets/builds are out of date with app/frontend; commit the rebuilt assets"
  fi
  echo "  pass: the committed frontend assets are up to date"

  echo "Building $gem_file"
  mkdir -p pkg
  rm -f "$gem_file"
  # The gemspec lists its files with git, which refuses to run in a repository owned by another user (e.g. the host's)
  ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm \
    -e GIT_CONFIG_COUNT=1 -e GIT_CONFIG_KEY_0=safe.directory -e GIT_CONFIG_VALUE_0=/var/source \
    ruby gem build skadi.gemspec --silent --output "$gem_file"
  [ -f "$gem_file" ] || fail "gem build did not create $gem_file"

  echo "Checking $gem_file"
  if ! tar -xOf "$gem_file" metadata.gz | gunzip | grep -Eq "^  version: ${version//./\\.}$"
  then
    fail "the gem's metadata does not have version $version"
  fi
  echo "  pass: the gem's metadata has version $version"

  gem_files=$(tar -xOf "$gem_file" data.tar.gz | tar -tzf -)
  for required in \
    CHANGELOG.md LICENSE.md README.md \
    lib/skadi.rb lib/skadi/version.rb lib/skadi/engine.rb \
    lib/generators/skadi/install/templates/skadi_initializer.rb \
    lib/generators/skadi/install/templates/skadi_migration.rb.erb \
    config/routes.rb \
    app/assets/builds/dashboard.js app/assets/builds/dashboard.css \
    app/assets/builds/skadi.js app/assets/builds/skadiVisit.js
  do
    echo "$gem_files" | grep -qx "$required" || fail "the gem is missing $required"
  done
  echo "  pass: the gem contains the library, generator templates, routes and built assets"

  if echo "$gem_files" | grep -Eq "^(test|app/frontend|node_modules|pkg)/"
  then
    fail "the gem contains development files: $(echo "$gem_files" | grep -E "^(test|app/frontend|node_modules|pkg)/" | head -n 3 | tr '\n' ' ')"
  fi
  echo "  pass: the gem doesn't contain tests or frontend sources"

  echo
  echo "Built $gem_file ($(du -h "$gem_file" | cut -f1), $(echo "$gem_files" | wc -l | tr -d ' ') files)"
  echo

  trap 'echo; echo "Cancelled: $gem_file was not pushed"; exit 130' INT
  read -r -p "Press enter to push it to RubyGems, or Ctrl-C to cancel " || { echo; echo "Cancelled: $gem_file was not pushed"; exit 1; }
  trap - INT

  # An API key in the environment is passed through; otherwise gem push asks to sign in
  push_env=()
  [ -n "$GEM_HOST_API_KEY" ] && push_env=(-e GEM_HOST_API_KEY)
  ${DOCKER_COMPOSE_COMMAND} run --remove-orphans --rm "${push_env[@]}" ruby gem push "$gem_file"
  exit 0
fi

if [ "$1" == "l" ] || [ "$1" == "log" ] || [ "$1" == "logs" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} logs "${@:2}"
    ${DOCKER_COMPOSE_COMMAND} logs "${@:2}"
    exit 0
fi

if [ "$1" == "ps" ]
then
    echo Running: ${DOCKER_COMPOSE_COMMAND} ps "${@:2}"
    ${DOCKER_COMPOSE_COMMAND} ps "${@:2}"
    exit 0
fi

echo Running: ${DOCKER_COMPOSE_COMMAND} "${@:1}"
${DOCKER_COMPOSE_COMMAND} "${@:1}"
