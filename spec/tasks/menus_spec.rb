# frozen_string_literal: true

require "rails_helper"
require "rake"

RSpec.describe "menus:import" do
  before do
    Rails.application.load_tasks unless Rake::Task.task_defined?("menus:import")
  end

  it "previews a named menu by default and prints the report" do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("APPLY").and_return(nil)
    preview = instance_double(Menus::Import, call: { applied: false })
    expect(Menus::Import).to receive(:new).with(a_kind_of(Menus::Hesburger), apply: false).and_return(preview)
    expect { Rake::Task["menus:import"].execute(source: "hesburger") }.to output(/"applied": false/).to_stdout
  end

  it "rejects an unknown source before making a request" do
    expect { Rake::Task["menus:import"].execute(source: "unknown") }.to raise_error(SystemExit).and output(/hesburger/).to_stderr
  end
end
