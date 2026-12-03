# frozen_string_literal: true

module MultiJSON
  # Thread-safe bounded cache for merged options hashes
  #
  # Each adapter class owns one store for load options and one for dump
  # options, because the merged options include the adapter's own
  # defaults: a store shared across adapters would hand a per-call
  # ``adapter:`` the options merged for a different adapter. Keeping the
  # store on the adapter class, rather than adding the adapter to the
  # key, leaves the hot path with a single Hash lookup. Each store is
  # bounded to prevent unbounded memory growth when options are
  # generated dynamically. The ``Store`` backend is chosen at load time
  # based on ``RUBY_ENGINE``: JRuby uses Concurrent::Map (shipped as a
  # runtime dependency of the java-platform gem); MRI and TruffleRuby
  # use a Hash guarded by a Mutex.
  #
  # @api private
  module OptionsCache
    # Default bound on the number of cached entries per store. Applications
    # that dynamically generate many distinct option hashes can raise this
    # via {.max_cache_size=}.
    DEFAULT_MAX_CACHE_SIZE = 1000

    # Dynamic require path so MRI (mutex_store) and JRuby
    # (concurrent_store) execute the same physical line, avoiding a
    # dead-branch ``require_relative`` that would otherwise drop
    # JRuby's line coverage below 100%.
    BACKENDS = {"jruby" => "concurrent_store"}.freeze
    private_constant :BACKENDS

    class << self
      # Maximum number of entries per cache store
      #
      # Applies to both the dump and load caches. Existing entries are
      # left in place until normal eviction trims them below a lowered
      # limit; call {.reset} if you need to evict immediately.
      #
      # @api public
      # @return [Integer] current cache size limit
      # @example
      #   MultiJSON::OptionsCache.max_cache_size = 5000
      #   MultiJSON::OptionsCache.max_cache_size  #=> 5000
      attr_reader :max_cache_size

      # Set the maximum number of entries per cache store
      #
      # @api public
      # @param value [Integer] positive entry cap
      # @return [Integer] the validated value
      # @raise [ArgumentError] when value is not a positive Integer
      # @example
      #   MultiJSON::OptionsCache.max_cache_size = 5000
      def max_cache_size=(value)
        raise ArgumentError, "max_cache_size must be a positive Integer, got #{value.inspect}" unless Integer === value && value.positive? # rubocop:disable Style/CaseEquality

        @max_cache_size = value
      end

      # Create a store that {.reset} clears
      #
      # The registry holds stores weakly, so a store goes away with the
      # adapter class that owns it. Each store is its own key and value,
      # so {.reset} could read either. It reads the value out of each
      # pair, because ``each_value`` and ``each_key`` would be
      # interchangeable and mutation testing can't tell them apart.
      #
      # @api private
      # @return [Store] new, registered store
      # @example
      #   MultiJSON::OptionsCache.new_store.fetch({}) { {} }  #=> {}
      def new_store
        store = Store.new
        Concurrency.synchronize(:options_cache_registry) { @stores[store] = store }
      end

      # Clear every registered store
      #
      # @api private
      # @return [void]
      # @example
      #   MultiJSON::OptionsCache.reset
      def reset
        Concurrency.synchronize(:options_cache_registry) { @stores.each { |_, store| store.reset } } # rubocop:disable Style/HashEachMethods
      end
    end

    @stores = ObjectSpace::WeakMap.new
    self.max_cache_size = DEFAULT_MAX_CACHE_SIZE
  end
end

require_relative "options_cache/#{MultiJSON::OptionsCache.send(:const_get, :BACKENDS).fetch(RUBY_ENGINE, "mutex_store")}"
