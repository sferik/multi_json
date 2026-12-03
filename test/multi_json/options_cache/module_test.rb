# frozen_string_literal: true

require_relative "../../test_helper"

# Tests for the store registry that OptionsCache.reset clears
class OptionsCacheModuleTest < Minitest::Test
  cover "MultiJSON::OptionsCache*"

  def setup
    MultiJSON::OptionsCache.reset
  end

  def test_new_store_returns_a_store
    assert_kind_of MultiJSON::OptionsCache::Store, MultiJSON::OptionsCache.new_store
  end

  def test_new_store_returns_a_fresh_store_each_time
    refute_same MultiJSON::OptionsCache.new_store, MultiJSON::OptionsCache.new_store
  end

  def test_reset_clears_every_registered_store
    stores = Array.new(2) { MultiJSON::OptionsCache.new_store }
    stores.each { |store| store.fetch(:key) { "cached" } }

    MultiJSON::OptionsCache.reset

    stores.each { |store| assert_nil store.fetch(:key, nil) }
  end

  def test_reset_leaves_unregistered_stores_alone
    store = MultiJSON::OptionsCache::Store.new
    store.fetch(:key) { "cached" }

    MultiJSON::OptionsCache.reset

    assert_equal "cached", store.fetch(:key, nil)
  end

  def test_reset_clears_adapter_stores
    json_gem_load_cache.fetch(:key) { "cached" }
    json_gem_dump_cache.fetch(:key) { "cached" }

    MultiJSON::OptionsCache.reset

    assert_nil json_gem_load_cache.fetch(:key, nil)
    assert_nil json_gem_dump_cache.fetch(:key, nil)
  end
end

# Tests that the store registry is only touched under its mutex
class OptionsCacheRegistryMutexTest < Minitest::Test
  cover "MultiJSON::OptionsCache*"

  def setup
    @mutex = MultiJSON::Concurrency.const_get(:MUTEXES).fetch(:options_cache_registry)
    @held = held = Struct.new(:value).new(false)
    @mutex.define_singleton_method(:synchronize) do |&block|
      held.value = true
      block.call
    end
  end

  def teardown
    @mutex.singleton_class.send(:remove_method, :synchronize)
  end

  def test_new_store_holds_the_registry_mutex
    MultiJSON::OptionsCache.new_store

    assert @held.value
  end

  def test_reset_holds_the_registry_mutex
    MultiJSON::OptionsCache.reset

    assert @held.value
  end
end
