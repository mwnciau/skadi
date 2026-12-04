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
