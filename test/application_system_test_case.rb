require "test_helper"

# Chrome 158 rejects Capybara 3.40's wildcard origin in its between-test storage reset.
Capybara::Selenium::Driver::ChromeDriver.prepend(Module.new do
  def execute_cdp(command, **params)
    return if command == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super
  end
end)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1600, 900 ]
end
