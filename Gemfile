# frozen_string_literal: true

source "https://rubygems.org"

gem "activesupport", ">= 8", require: false
gem "concurrent-ruby", ">= 1.2", require: false
gem "json", ">= 2", require: false

# Duel and duel-rank require Ruby 3.3 or later
if Gem::Version.new(RUBY_VERSION) >= Gem::Version.new("3.3")
  gem "duel", ">= 0.4"
  gem "duel-rank", ">= 0.4"
end
gem "minitest", ">= 5.20"
gem "mutant-minitest", ">= 0.12"
gem "rake", ">= 13.1"
if RUBY_ENGINE == "jruby"
  # rdoc 8 depends on rbs, whose native extension does not build on JRuby
  gem "rdoc", ">= 7.0.3", "< 8"
else
  gem "rdoc", ">= 7.0.3"
end
gem "rubocop", ">= 1.62.1"
gem "rubocop-minitest", ">= 0.35"
gem "rubocop-performance", ">= 1.20.2"
gem "rubocop-rake", ">= 0.6.0"
gem "simplecov", ">= 1"
gem "standard", ">= 1.35.1"
gem "steep", ">= 1.10", platforms: %i[ruby windows]
# RBS 4.3 declares ObjectSpace::WeakMap, which sig/ no longer stubs (RBS
# 4.2 and later require Ruby 3.3, so Steep runs on Ruby 3.3 or later)
gem "rbs", ">= 4.3", platforms: %i[ruby windows] if Gem::Version.new(RUBY_VERSION) >= Gem::Version.new("3.3")
gem "yard", ">= 0.9.38"
gem "yardstick", ">= 0.9.9"

gem "fast_jsonparser", ">= 0.6", platforms: %i[ruby windows], require: false
gem "jrjackson", ">= 0.4.18", platforms: [:jruby], require: false
gem "oj", ">= 3", platforms: %i[ruby windows], require: false

gemspec

# For profiles of regressions (StackProf runs on CRuby only)
gem "stackprof", platforms: :mri
