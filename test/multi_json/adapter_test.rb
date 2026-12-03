# frozen_string_literal: true

require_relative "../test_helper"
require "multi_json/adapters/json_gem"
require "stringio"

class AdapterInheritanceTest < Minitest::Test
  cover "MultiJSON::Adapter*"

  def test_subclass_inherits_parent_default_load_options
    parent = Class.new(MultiJSON::Adapter) do
      defaults :load, {symbolize_names: true}
    end

    child = Class.new(parent)

    assert_equal({symbolize_names: true}, child.default_load_options)
  end

  def test_subclass_inherits_parent_default_dump_options
    parent = Class.new(MultiJSON::Adapter) do
      defaults :dump, {pretty: true}
    end

    child = Class.new(parent)

    assert_equal({pretty: true}, child.default_dump_options)
  end

  def test_subclass_without_default_options_falls_back_to_empty
    parent = Class.new(MultiJSON::Adapter)
    child = Class.new(parent)

    assert_empty(child.default_load_options)
    assert_empty(child.default_dump_options)
  end

  def test_default_load_options_propagates_after_subclass_definition
    parent = Class.new(MultiJSON::Adapter)
    child = Class.new(parent)
    parent.defaults :load, {symbolize_names: true}

    assert_equal({symbolize_names: true}, child.default_load_options)
  end

  def test_default_dump_options_propagates_after_subclass_definition
    parent = Class.new(MultiJSON::Adapter)
    child = Class.new(parent)
    parent.defaults :dump, {pretty: true}

    assert_equal({pretty: true}, child.default_dump_options)
  end

  def test_subclass_default_load_options_overrides_parent
    parent = Class.new(MultiJSON::Adapter) { defaults :load, {symbolize_names: true} }
    child = Class.new(parent) { defaults :load, {symbolize_names: false} }

    assert_equal({symbolize_names: false}, child.default_load_options)
    assert_equal({symbolize_names: true}, parent.default_load_options)
  end
end

class AdapterLoadTest < Minitest::Test
  cover "MultiJSON::Adapter*"

  def test_load_returns_nil_for_nil_input
    assert_nil MultiJSON::Adapters::JsonGem.load(nil)
  end

  def test_load_returns_nil_for_empty_string
    assert_nil MultiJSON::Adapters::JsonGem.load("")
  end

  def test_load_returns_nil_for_whitespace_only_string
    assert_nil MultiJSON::Adapters::JsonGem.load("   \n\t  ")
  end

  def test_load_reads_from_io_object
    io = StringIO.new('{"key": "value"}')
    result = MultiJSON::Adapters::JsonGem.load(io)

    assert_equal({"key" => "value"}, result)
  end

  def test_load_parses_valid_json
    result = MultiJSON::Adapters::JsonGem.load('{"name": "test"}')

    assert_equal({"name" => "test"}, result)
  end

  def test_load_with_symbolize_names_option
    result = MultiJSON::Adapters::JsonGem.load('{"name": "test"}', symbolize_names: true)

    assert_equal({name: "test"}, result)
  end

  def test_load_handles_invalid_utf8_in_blank_check
    # Invalid UTF-8 byte sequence that triggers ArgumentError in blank? regex
    # The blank? method rescues ArgumentError and returns false, allowing parse to proceed
    # This test verifies blank? doesn't crash on invalid UTF-8
    invalid_utf8 = (+"\xFF\xFE").force_encoding("UTF-8")

    # Should raise parse error, not ArgumentError from blank check
    assert_raises(JSON::ParserError) do
      MultiJSON::Adapters::JsonGem.load(invalid_utf8)
    end
  end
end

class AdapterDumpTest < Minitest::Test
  cover "MultiJSON::Adapter*"

  def test_dump_converts_hash_to_json
    result = MultiJSON::Adapters::JsonGem.dump({name: "test"})

    assert_equal '{"name":"test"}', result
  end

  def test_dump_converts_array_to_json
    result = MultiJSON::Adapters::JsonGem.dump([1, 2, 3])

    assert_equal "[1,2,3]", result
  end

  def test_dump_with_adapter_option_strips_adapter_from_cached_options
    result = MultiJSON::Adapters::JsonGem.dump({key: "value"}, adapter: :oj)

    assert_equal '{"key":"value"}', result
  end

  def test_dump_with_json_state_options
    # JSON gem 2.x passes JSON::State objects which don't respond to Hash methods
    # like #except - ensure we convert to Hash first (GitHub issue #59)
    state = JSON::State.new(indent: "  ")
    result = MultiJSON::Adapters::JsonGem.dump({key: "value"}, state)

    assert_includes result, "key"
    assert_includes result, "value"
  end

  def test_dump_with_object_responding_to_to_h
    # Test that any object responding to #to_h works as options
    options_like = Struct.new(:indent).new("  ")
    def options_like.to_h = {indent: indent}

    result = MultiJSON::Adapters::JsonGem.dump({key: "value"}, options_like)

    assert_includes result, "key"
    assert_includes result, "value"
  end
end

class AdapterDefaultsTest < Minitest::Test
  cover "MultiJSON::Adapter*"

  def test_defaults_sets_load_options
    adapter = Class.new(MultiJSON::Adapter) do
      defaults :load, {symbolize_names: true}
    end

    assert_equal({symbolize_names: true}, adapter.default_load_options)
  end

  def test_defaults_sets_dump_options
    adapter = Class.new(MultiJSON::Adapter) do
      defaults :dump, {pretty: true}
    end

    assert_equal({pretty: true}, adapter.default_dump_options)
  end

  def test_defaults_freezes_options
    adapter = Class.new(MultiJSON::Adapter) do
      defaults :load, {foo: :bar}
    end

    assert_predicate adapter.default_load_options, :frozen?
  end

  def test_defaults_raises_on_unknown_action
    error = assert_raises(ArgumentError) do
      Class.new(MultiJSON::Adapter) { defaults :encode, {foo: :bar} }
    end

    assert_match(/:load or :dump/, error.message)
    assert_match(/:encode/, error.message)
  end

  def test_defaults_raises_on_non_hash_value
    error = assert_raises(ArgumentError) do
      Class.new(MultiJSON::Adapter) { defaults :load, "not a hash" }
    end

    assert_match(/Hash/, error.message)
  end
end

class AdapterCachedOptionsTest < Minitest::Test
  cover "MultiJSON::Adapter*"

  def test_cached_options_merges_adapter_and_global_options
    MultiJSON.use :json_gem
    MultiJSON::OptionsCache.reset

    # Set global options
    original_load_options = MultiJSON.load_options
    MultiJSON.load_options = {symbolize_names: true}

    result = MultiJSON::Adapters::JsonGem.load('{"key": "value"}')

    assert_equal({key: "value"}, result)
  ensure
    MultiJSON.load_options = original_load_options
  end

  def test_options_without_adapter_freezes_result
    MultiJSON.use :json_gem
    MultiJSON::OptionsCache.reset

    MultiJSON::Adapters::JsonGem.load("{}", symbolize_names: true)
    cache = MultiJSON::Adapters::JsonGem.send(:load_options_cache).instance_variable_get(:@cache)

    refute_empty cache
  end
end

class AdapterCacheIsolationTest < Minitest::Test
  cover "MultiJSON::Adapter*"

  class SymbolizingAdapter < MultiJSON::Adapters::JsonGem
    defaults :load, symbolize_names: true
    defaults :dump, pretty: true
  end

  def setup
    MultiJSON::OptionsCache.reset
  end

  def test_load_does_not_reuse_options_merged_for_another_adapter
    assert_equal({a: 1}, SymbolizingAdapter.load('{"a":1}'))
    assert_equal({"a" => 1}, MultiJSON::Adapters::JsonGem.load('{"a":1}'))
  end

  def test_dump_does_not_reuse_options_merged_for_another_adapter
    assert_equal %({\n  "a": 1\n}), SymbolizingAdapter.dump({a: 1})
    assert_equal '{"a":1}', MultiJSON::Adapters::JsonGem.dump({a: 1})
  end
end

class AdapterOptionsCacheStoreTest < Minitest::Test
  cover "MultiJSON::Adapter*"

  def test_each_adapter_class_has_its_own_stores
    subclass = Class.new(MultiJSON::Adapters::JsonGem)

    refute_same json_gem_load_cache, subclass.send(:load_options_cache)
    refute_same json_gem_dump_cache, subclass.send(:dump_options_cache)
  end

  def test_load_and_dump_stores_are_separate
    refute_same json_gem_load_cache, json_gem_dump_cache
  end

  def test_an_adapter_keeps_its_stores
    assert_same json_gem_load_cache, json_gem_load_cache
    assert_same json_gem_dump_cache, json_gem_dump_cache
  end
end
