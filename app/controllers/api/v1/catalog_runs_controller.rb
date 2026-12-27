# frozen_string_literal: true

class Api::V1::CatalogRunsController < Api::V1::CatalogController
  before_action :require_admin

  rescue_from CatalogRun::Conflict do
    render_validation_error(base: "Check the store and run status. Resume or cancel existing work before starting another run.")
  end

  def index
    scope = CatalogRun.includes(:store).order(id: :desc)
    active = scope.where(state: %w[queued running paused])
    recent = scope.where(state: %w[completed cancelled]).limit(12)
    respond({ runs: (active + recent).map(&:details), pending_nutrition: NutritionMatch.pending.count,
      photo_index: PhotoIndexRun.current&.details })
  end

  def retry_photos
    run = PhotoIndexRun.current
    raise PhotoIndexRun::Busy unless run

    token = run.queue!
    PhotoIndexRetryJob.perform_later(token, Current.user.id)
    respond({ photo_index: run.details }, status: :accepted)
  rescue PhotoIndexRun::Busy
    render_validation_error(base: "No photos are ready to retry. Check the latest indexing progress.")
  end

  def show
    rows = current_run.entries.order(:id)
    rows = rows.where(outcome: %w[review failed]) if params[:filter] == "issues"
    page = paginate(rows)
    entries = page[:records].map do |entry|
      data = entry.payload
      { id: entry.id, external_id: entry.external_id, outcome: entry.outcome,
        name: data["name"] || data.dig("offer", "name"), url: data["url"] }
    end
    respond({ run: current_run.details, entries: entries, pagination: page[:pagination] })
  end

  def duplicates
    page = paginate(Catalog::Duplicates.new.report)
    respond({ groups: page[:records], pagination: page[:pagination] })
  end

  def create
    preview = params.fetch(:dry_run, true)
    raise ActionController::ParameterMissing, :dry_run unless [ true, false ].include?(preview)

    runs = Catalog::Launch.call(user: Current.user, operation: params.expect(:operation), source: params.expect(:source), dry_run: preview)
    runs.each { |run| CatalogJob.perform_later(run.id) }
    respond({ runs: runs.map(&:details) }, status: :accepted)
  end

  def pause
    current_run.pause!
    respond({ run: current_run.details })
  end

  def resume
    current_run.resume!
    CatalogJob.perform_later(current_run.id)
    respond({ run: current_run.details }, status: :accepted)
  end

  def cancel
    current_run.cancel!
    respond({ run: current_run.details })
  end

  private

  def current_run
    @current_run ||= CatalogRun.find(food_id(:id))
  end

  def paginate(scope)
    Paginate.for(scope: scope, page: params[:page], per_page: params[:per_page])
  end
end
