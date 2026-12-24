module RedmineIssueDatetime
  # Adds the sidecar association and the mirror logic to Issue.
  #
  # The sync runs in two steps: journal details must be in place before
  # the core create_journal after_save callback writes the journal, so
  # the new timestamps are computed (and journalized) in before_save and
  # persisted to the sidecar row in after_save.
  #
  # The before_save step is prepended so that it also runs ahead of core's
  # force_updated_on_change, which only touches the issue when it already sees
  # a changed attribute or a journal detail.
  module IssueExtension
    extend ActiveSupport::Concern

    included do
      has_one :issue_datetime, dependent: :destroy

      safe_attributes 'start_time',
                      if: ->(issue, user) { issue.issue_time_editable?('start_date', user) }
      safe_attributes 'due_time',
                      if: ->(issue, user) { issue.issue_time_editable?('due_date', user) }
      # "All day" clears both times, so it needs both.
      safe_attributes 'all_day',
                      if: lambda { |issue, user|
                        %w[start_date due_date].all? { |date| issue.issue_time_editable?(date, user) }
                      }

      validate :validate_issue_datetime_range
      before_save :prepare_issue_datetime_sync, prepend: true
      after_save :persist_issue_datetime
      prepend Rescheduling
    end

    # Core moves the issues that follow a changed one with reschedule_on! and
    # ignores a refused save, so the validation must not stand in the way.
    module Rescheduling
      def reschedule_on!(*)
        @issue_datetime_rescheduling = true
        super
      ensure
        @issue_datetime_rescheduling = false
      end
    end

    # Whether the user may change the time belonging to start_date or due_date.
    # The rules are the ones core applies to the date itself. safe_attribute?
    # cannot be asked for the date here, because it evaluates the conditions of
    # all safe attributes, including the ones calling this.
    def issue_time_editable?(date_attribute, user = User.current)
      RedmineIssueDatetime.enabled_for?(tracker_id) &&
        (new_record? || attributes_editable?(user)) &&
        !dates_derived? &&
        disabled_core_fields.exclude?(date_attribute) &&
        read_only_attribute_names(user).exclude?(date_attribute)
    end

    def start_time=(value)
      @start_time_input = value
    end

    def due_time=(value)
      @due_time_input = value
    end

    # "All day" means "no times"; there is no stored flag. Setting it to
    # true clears both times. The flag is applied during the save, not
    # here, so it wins regardless of the order the attributes were
    # assigned in.
    def all_day=(value)
      @all_day_input = ActiveRecord::Type::Boolean.new.cast(value)
    end

    def all_day
      return @all_day_input unless @all_day_input.nil?

      source = issue_datetime_source
      source.nil? || source.blank_times?
    end
    alias all_day? all_day

    def start_time
      issue_datetime_reader(@start_time_input, :starts_at)
    end

    def due_time
      issue_datetime_reader(@due_time_input, :ends_at)
    end

    private

    # A copied issue has no sidecar row of its own yet, so the original's row is
    # the source. This is what makes a copy keep its times, and what the copy
    # form is filled from. Core exposes the original only as the @copied_from
    # ivar (its public API is just copy?).
    def issue_datetime_source
      return issue_datetime if issue_datetime
      return unless new_record? && copy? && RedmineIssueDatetime.enabled_for?(tracker_id)

      @copied_from.issue_datetime
    end

    def issue_datetime_reader(input, column)
      return RedmineIssueDatetime.format_time_of_day(input) if input.acts_like?(:time)

      input || RedmineIssueDatetime.format_time_of_day(issue_datetime_source&.public_send(column))
    end

    # The timestamps this save would store, as [starts_at, ends_at], or nil when
    # it does not affect them.
    #
    # Inputs only count while the tracker is enabled. A row that already exists
    # follows date changes either way: left behind, it would disagree with the
    # core date, and the repair task would then restore the outdated date.
    def pending_issue_datetimes
      enabled = RedmineIssueDatetime.enabled_for?(tracker_id)
      # Ticking "all day" clears both times, even if the (disabled) time
      # inputs still submitted stale values.
      start_input, due_input =
        if !enabled then [nil, nil]
        elsif @all_day_input then ['', '']
        else [@start_time_input, @due_time_input]
        end

      source = issue_datetime_source
      return if source.nil? && start_input.blank? && due_input.blank?
      return if start_input.nil? && due_input.nil? &&
                !will_save_change_to_start_date? && !will_save_change_to_due_date?

      [RedmineIssueDatetime.combine(start_date, start_input, source&.starts_at),
       RedmineIssueDatetime.combine(due_date, due_input, source&.ends_at)]
    end

    # Without the tracker the times are hidden, and a user could not correct them.
    def validate_issue_datetime_range
      return if @issue_datetime_rescheduling || !RedmineIssueDatetime.enabled_for?(tracker_id)

      new_starts, new_ends = pending_issue_datetimes
      return if new_starts.nil? || new_ends.nil? || new_ends >= new_starts

      errors.add(:due_date, :greater_than_start_date) if errors[:due_date].empty?
    end

    def prepare_issue_datetime_sync
      @issue_datetime_pending = nil
      new_starts, new_ends = pending = pending_issue_datetimes
      return if pending.nil?

      # Only reachable when the range was not validated: the tracker is disabled,
      # or core moves the dates itself (from subtasks, or after a preceding
      # issue) and would ignore a refused save. The dates win, and the due time
      # that no longer fits is dropped.
      new_ends = nil if new_starts && new_ends && new_ends < new_starts

      source = issue_datetime_source
      journalize_issue_datetime('start_time', source&.starts_at, new_starts)
      journalize_issue_datetime('due_time', source&.ends_at, new_ends)
      # Without a journal nothing else marks a time-only change on the issue.
      updated_on_will_change! if [source&.starts_at, source&.ends_at] != [new_starts, new_ends]

      @issue_datetime_pending = {starts_at: new_starts, ends_at: new_ends}
    end

    def persist_issue_datetime
      pending = @issue_datetime_pending
      @issue_datetime_pending = nil
      @start_time_input = nil
      @due_time_input = nil
      @all_day_input = nil
      return if pending.nil?

      record = issue_datetime || build_issue_datetime
      record.assign_attributes(pending)
      if record.starts_at.nil? && record.ends_at.nil?
        record.destroy unless record.new_record?
        association(:issue_datetime).reset
      elsif record.changed?
        record.save!
      end
    end

    # The same clock time on the same day is a different moment only in the hour
    # that is repeated when clocks go back.
    def other_pass_of_repeated_hour?(old_value, new_value)
      return false if old_value.nil? || new_value.nil? || old_value == new_value

      zone = RedmineIssueDatetime.reference_zone
      old_value.in_time_zone(zone).to_date == new_value.in_time_zone(zone).to_date
    end

    def journalize_issue_datetime(prop_key, old_value, new_value)
      return unless current_journal

      old_text = RedmineIssueDatetime.format_time_of_day(old_value)
      new_text = RedmineIssueDatetime.format_time_of_day(new_value)
      if old_text == new_text
        return unless other_pass_of_repeated_hour?(old_value, new_value)

        old_text, new_text = [old_value, new_value].zip([old_text, new_text]).map do |value, text|
          "#{text} #{RedmineIssueDatetime.zone_abbreviation(value)}"
        end
      end

      current_journal.details << JournalDetail.new(
        property: 'attr', prop_key: prop_key,
        old_value: old_text, value: new_text
      )
    end
  end
end
