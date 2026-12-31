namespace :diary do
  desc "Preview missing diary nutrients. APPLY=1 fills compatible values and indexes remaining gaps."
  task repair_nutrition: :environment do
    apply = ENV["APPLY"] == "1"
    puts Nutrition::DiaryRepair.run(apply: apply).merge(applied: apply).to_json
  end
end
