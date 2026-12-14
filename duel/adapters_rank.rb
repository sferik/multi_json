# frozen_string_literal: true

# Whether AdapterSelector's preference order, which detection tries the
# adapters in, is still fastest first on this Ruby: `duel rank` measures
# each adapter against every one after it, and fails where a later one
# is more than 10% faster.
#
# Every sample parses and generates a payload of each shape in
# duel_helper.rb, and an adapter is judged by the geometric mean of those
# six times, so parsing and generating count the same, and so does each
# shape. (An adapter that only parses, fast_jsonparser, generates with
# the one detection would pick next.) Each payload is 25 to 50 KB of
# JSON: payloads far apart in size can't share a sample, as Duel sizes it
# to time the quickest case while the largest's allocations fit in it.

require_relative "duel_helper"

# The cases each adapter is ranked on, and why one is left out.
module AdapterRank
  PAYLOADS = {
    "flat" => DuelPayloads.flat_scalars(1_000),
    "records" => DuelPayloads.nested_records(100),
    "arrays" => DuelPayloads.array_heavy(600)
  }.freeze

  # Each payload's JSON to parse, and its object to generate.
  CASES = PAYLOADS.each_with_object({}) do |(name, object), cases|
    cases["parse #{name}"] = [:load, DuelPayloads.json(object)].freeze
    cases["generate #{name}"] = [:dump, object].freeze
  end.freeze

  module_function

  def adapter(name) = MultiJSON::AdapterSelector.send(:load_adapter, name)

  # Why this Ruby can't rank the adapter +name+d, or nil where it can:
  # fast_jsonparser and oj have no JRuby build, and jrjackson has only
  # that one.
  def missing(name)
    adapter(name)
    nil
  rescue MultiJSON::AdapterError => e
    "it doesn't load on #{RUBY_ENGINE}: #{e.message.lines.first&.chomp}"
  end
end

# On JRuby, the process's CPU time, not the thread's: its garbage
# collector runs on threads of its own, and an adapter that allocates
# more should pay for that. (On CRuby, Duel holds the collector off
# during each sample, so neither clock counts it.)
duel_rank "adapters", order: MultiJSON::AdapterSelector::REQUIREMENT_MAP.keys, skip: AdapterRank.method(:missing),
  cases: AdapterRank::CASES, limit: 1.10, cpu: (RUBY_ENGINE == "ruby") ? :thread : :process do |name, (operation, input)|
  once { @adapter = AdapterRank.adapter(name) }
  @adapter.public_send(operation, input)
end
