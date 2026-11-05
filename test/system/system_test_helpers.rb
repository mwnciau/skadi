module SystemTestHelpers
  # Beacons are sent asynchronously by the browser, so poll until the block is truthy
  def wait_for(timeout: Capybara.default_max_wait_time)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + timeout

    loop do
      result = yield
      if result
        self.assertions += 1
        return result
      end

      flunk "Timed out after #{timeout}s waiting for condition" if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.1
    end
  end

  def verified_views = Skadi::View.where(verified: true)

  def wait_for_verified_views(count)
    wait_for { verified_views.count >= count }
    verified_views.order(:id)
  end

  def demographic_names = Skadi::Demographic.pluck(:name)
end
