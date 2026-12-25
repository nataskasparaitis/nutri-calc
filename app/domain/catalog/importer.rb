# frozen_string_literal: true

class Catalog::Importer < Catalog::Discovery
  def initialize(run)
    super(run.store)
    @run = run
    @reader = Catalog::Reader.new(@store)
    @publisher = Catalog::Publisher.new(run)
  end

  def prepare(input)
    data = @reader.read(input)
    checked_at = input[:checked_at] || Time.current
    -> { @publisher.call(data, checked_at) }
  end
end
