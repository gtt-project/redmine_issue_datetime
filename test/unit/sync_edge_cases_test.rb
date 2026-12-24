require File.expand_path('../test_helper', __dir__)

# Paths that reach the time sync without going through a plain form edit.
class SyncEdgeCasesTest < ActiveSupport::TestCase
  include IssueDatetimeTestHelper

  fixtures :projects, :users, :email_addresses, :trackers, :projects_trackers,
           :issue_statuses, :issues, :enumerations, :enabled_modules,
           :members, :member_roles, :roles, :versions, :workflows

  def setup
    @issue = Issue.find(1)
    @tracker_id = @issue.tracker_id
    enable_issue_datetime(@tracker_id)
    @issue.update!(start_date: Date.new(2026, 8, 3), start_time: '15:00',
                   due_date: Date.new(2026, 8, 5), due_time: '09:00')
    @issue.reload
  end

  # Redmine saves derived parent dates with validate: false and ignores the
  # result, so refusing the save would silently leave the old dates in place.
  test 'a save without validation keeps the dates and drops an inverted due time' do
    @issue.start_date = @issue.due_date = Date.new(2026, 8, 3)

    assert @issue.save(validate: false)
    @issue.reload
    assert_equal Date.new(2026, 8, 3), @issue.due_date
    assert_equal Time.utc(2026, 8, 3, 15, 0), @issue.issue_datetime.starts_at
    assert_nil @issue.issue_datetime.ends_at
  end

  test 'a parent keeps following its subtasks when its times would invert' do
    child = Issue.generate!(project: @issue.project,
                            tracker: @issue.project.trackers.where.not(id: @tracker_id).first,
                            parent_issue_id: @issue.id,
                            start_date: Date.new(2026, 8, 3), due_date: Date.new(2026, 8, 5))
    child.update!(due_date: Date.new(2026, 8, 3))

    assert_equal Date.new(2026, 8, 3), @issue.reload.due_date
  end

  test 'an inverted range entered by a user is a validation error' do
    @issue.due_date = Date.new(2026, 8, 3)

    assert_not @issue.valid?
    assert @issue.errors[:due_date].any?
    assert_not @issue.save
  end

  test 'hidden times do not block a date change while the tracker is disabled' do
    enable_issue_datetime(nil)

    assert @issue.update(due_date: Date.new(2026, 8, 3)), @issue.errors.full_messages.inspect
    assert_nil @issue.reload.issue_datetime.ends_at
  end

  # Core ignores the result of this save. Saturday to Sunday has no working
  # days, so both dates land on the same Monday.
  test 'an issue that follows another one is moved even if its times would invert' do
    @issue.update!(start_date: Date.new(2026, 8, 8), due_date: Date.new(2026, 8, 9))
    with_settings non_working_week_days: %w[6 7] do
      preceding = Issue.generate!(project: @issue.project,
                                  start_date: Date.new(2026, 8, 3), due_date: Date.new(2026, 8, 7))
      IssueRelation.create!(issue_from: preceding, issue_to: @issue, relation_type: IssueRelation::TYPE_PRECEDES)
      preceding.reload.update!(due_date: Date.new(2026, 8, 14))
    end

    @issue.reload
    assert_equal [Date.new(2026, 8, 17)] * 2, [@issue.start_date, @issue.due_date]
    assert_nil @issue.issue_datetime.ends_at
  end

  # Otherwise the row goes stale, and a later repair would write the old date
  # back over the current one.
  test 'dates changed while the tracker is disabled keep the stored times in step' do
    enable_issue_datetime(nil)
    @issue.update!(start_date: Date.new(2026, 8, 4))

    assert_equal Time.utc(2026, 8, 4, 15, 0), @issue.reload.issue_datetime.starts_at
    assert_empty RedmineIssueDatetime::DriftCheck.new.findings
  end

  test 'time inputs are ignored while the tracker is disabled' do
    enable_issue_datetime(nil)
    @issue.start_time = '10:00'
    @issue.start_date = Date.new(2026, 8, 4)
    assert @issue.save

    assert_equal Time.utc(2026, 8, 4, 15, 0), @issue.reload.issue_datetime.starts_at
  end

  # The copy form is filled from these readers; an "all day" box ticked by
  # mistake would clear the times on submit.
  test 'an unsaved copy reports the times of its original' do
    copy = @issue.copy

    assert_equal '15:00', copy.start_time
    assert_equal '09:00', copy.due_time
    assert_not copy.all_day
  end

  # updated_on and lock_version are what API clients and concurrent edits rely
  # on to notice a change.
  test 'changing only a time touches the issue' do
    @issue.update_column(:updated_on, 1.day.ago)
    @issue.reload
    before = @issue.updated_on
    version = @issue.lock_version
    @issue.init_journal(User.find(2))
    @issue.start_time = '16:00'
    assert @issue.save

    assert_operator @issue.reload.updated_on, :>, before
    assert_operator @issue.lock_version, :>, version
  end

  test 'changing only a time touches the issue without a journal as well' do
    @issue.update_column(:updated_on, 1.day.ago)
    @issue.reload
    before = @issue.updated_on
    @issue.start_time = '16:00'
    assert @issue.save

    assert_operator @issue.reload.updated_on, :>, before
  end

  test 'saving without any change does not touch the issue' do
    @issue.update_column(:updated_on, 1.day.ago)
    @issue.reload
    before = @issue.updated_on
    @issue.start_time = '15:00'
    assert @issue.save

    assert_equal before, @issue.reload.updated_on
  end

  # The form submits both times on every edit, so an unrelated edit must not
  # move a time that was stored under a finer step.
  test 'resubmitting an unchanged time does not snap it to a new step' do
    enable_issue_datetime(@tracker_id, step: 5)
    @issue.update!(start_time: '15:05')
    enable_issue_datetime(@tracker_id, step: 60)
    @issue.reload
    @issue.start_time = '15:05'
    assert @issue.save

    assert_equal Time.utc(2026, 8, 3, 15, 5), @issue.reload.issue_datetime.starts_at
  end

  # 01:30 happens twice on this day in New York: 05:30Z and 06:30Z.
  test 'a timestamp in the repeated hour of a clock change keeps its instant' do
    enable_issue_datetime(@tracker_id, zone: 'Eastern Time (US & Canada)')
    second = Time.utc(2026, 11, 1, 6, 30)
    @issue.start_date = Date.new(2026, 11, 1)
    @issue.due_date = nil
    @issue.start_time = second
    assert @issue.save
    assert_equal second, @issue.reload.issue_datetime.starts_at

    @issue.start_time = '01:30'
    @issue.subject = 'Unrelated edit'
    assert @issue.save
    assert_equal second, @issue.reload.issue_datetime.starts_at
  end

  # 01:58 before the change rounds up to 02:00, when the clock shows 01:00.
  test 'rounding across a clock change moves a timestamp by minutes, not by an hour' do
    enable_issue_datetime(@tracker_id, zone: 'Eastern Time (US & Canada)')
    @issue.start_date = Date.new(2026, 11, 1)
    @issue.due_date = nil
    @issue.start_time = Time.utc(2026, 11, 1, 5, 58)
    assert @issue.save

    assert_equal Time.utc(2026, 11, 1, 6, 0), @issue.reload.issue_datetime.starts_at
  end

  test 'the history shows a change to the other pass of a repeated hour' do
    enable_issue_datetime(@tracker_id, zone: 'Eastern Time (US & Canada)')
    @issue.update!(start_date: Date.new(2026, 11, 1), due_date: nil, start_time: Time.utc(2026, 11, 1, 5, 30))
    @issue.reload.init_journal(User.find(1))
    @issue.update!(start_time: Time.utc(2026, 11, 1, 6, 30))

    detail = @issue.journals.reload.last.details.find { |d| d.prop_key == 'start_time' }
    assert_equal ['01:30 EDT', '01:30 EST'], [detail.old_value, detail.value]
  end

  test 'times are validated again after core failed to move the issue' do
    @issue.subject = ''
    @issue.reschedule_on!(Date.new(2026, 8, 10))
    @issue.reload
    @issue.due_date = @issue.start_date

    assert_not @issue.valid?
  end
end
