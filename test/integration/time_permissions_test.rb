require File.expand_path('../test_helper', __dir__)

# A time follows the permissions of the date it belongs to.
class TimePermissionsTest < Redmine::ApiTest::Base
  include IssueDatetimeTestHelper

  fixtures :projects, :users, :email_addresses, :trackers, :projects_trackers,
           :issue_statuses, :issues, :enumerations, :enabled_modules,
           :members, :member_roles, :roles, :workflows

  def setup
    Setting.rest_api_enabled = '1'
    @issue = Issue.find(1)
    enable_issue_datetime(@issue.tracker_id)
    @issue.update!(start_date: Date.new(2026, 8, 3), start_time: '09:15',
                   due_date: Date.new(2026, 8, 4), due_time: '17:00')
    @issue.reload
    @user = User.find(2)
    @role = Role.find(1)
  end

  test 'a user who may only add notes cannot change times through the issue form' do
    @role.remove_permission!(:edit_issues, :edit_own_issues)
    @role.add_permission!(:add_issue_notes)

    put "/issues/#{@issue.id}.json",
        params: {issue: {notes: 'hello', start_time: '11:00', due_time: '12:00'}}.to_json,
        headers: json_headers
    assert_response :no_content
    put "/issues/#{@issue.id}.json",
        params: {issue: {notes: 'hello', all_day: '1'}}.to_json, headers: json_headers

    assert_times '09:15', '17:00'
  end

  test 'a time is read-only when the workflow makes its date read-only' do
    read_only!('start_date')
    @issue.send(:safe_attributes=, {'start_time' => '11:00', 'due_time' => '18:00'}, @user)
    assert @issue.save

    assert_times '09:15', '18:00'
  end

  test 'all day needs both dates to be editable' do
    read_only!('start_date')
    @issue.send(:safe_attributes=, {'all_day' => '1'}, @user)
    assert @issue.save

    assert_times '09:15', '17:00'
  end

  test 'the endpoint refuses a date the workflow makes read-only' do
    read_only!('start_date')
    put "/issues/#{@issue.id}/datetime.json",
        params: {starts_at: '2026-08-10T09:15:00Z'}.to_json, headers: json_headers
    assert_response :forbidden
    delete "/issues/#{@issue.id}/datetime.json", headers: credentials('jsmith')
    assert_response :forbidden
    assert_equal Date.new(2026, 8, 3), @issue.reload.start_date
    assert_times '09:15', '17:00'

    put "/issues/#{@issue.id}/datetime.json",
        params: {ends_at: '2026-08-05T16:00:00Z'}.to_json, headers: json_headers
    assert_response :success
  end

  test 'the endpoint refuses dates derived from subtasks' do
    Issue.generate!(project: @issue.project, tracker: @issue.tracker, parent_issue_id: @issue.id,
                    start_date: Date.new(2026, 8, 3), due_date: Date.new(2026, 8, 4))
    with_settings parent_issue_dates: 'derived' do
      put "/issues/#{@issue.id}/datetime.json",
          params: {starts_at: '2026-08-10T09:15:00Z'}.to_json, headers: json_headers
      assert_response :forbidden
    end
    assert_equal Date.new(2026, 8, 3), @issue.reload.start_date
  end

  test 'the endpoint deletes a start time when only the due date is read-only' do
    @issue.update!(due_time: '')
    read_only!('due_date')
    delete "/issues/#{@issue.id}/datetime.json", headers: credentials('jsmith')

    assert_response :no_content
    assert_times nil, nil
  end

  test 'the form offers a time only next to a date the user may change' do
    read_only!('due_date')
    log_user('jsmith', 'jsmith')
    get "/issues/#{@issue.id}/edit"

    assert_select 'input[name=?]', 'issue[start_time]'
    assert_select 'input[name=?]', 'issue[due_time]', 0
    assert_select 'input[name=?]', 'issue[all_day]', 0
    assert_select '.issue-datetime-zone', 1
  end

  # Core caches the safe attributes before the submitted tracker is assigned.
  test 'the form keeps the time fields after a tracker change and a refused save' do
    other = @issue.project.trackers.where.not(id: @issue.tracker_id).first
    enable_issue_datetime(other.id)
    log_user('jsmith', 'jsmith')
    get "/projects/#{@issue.project.identifier}/issues/new", params: {issue: {tracker_id: other.id}}
    assert_select 'input[name=?]', 'issue[start_time]'

    post "/projects/#{@issue.project.identifier}/issues",
         params: {issue: {tracker_id: other.id, subject: '', start_date: '2026-08-03', start_time: '10:15'}}
    assert_select 'input[name=?][value=?]', 'issue[start_time]', '10:15'
  end

  private

  def json_headers
    {'Content-Type' => 'application/json'}.merge(credentials('jsmith'))
  end

  def read_only!(field)
    WorkflowPermission.where(tracker_id: @issue.tracker_id).delete_all
    WorkflowPermission.create!(role: @role, tracker: @issue.tracker,
                               old_status_id: @issue.status_id, field_name: field, rule: 'readonly')
  end

  def assert_times(start_time, due_time)
    issue = Issue.find(@issue.id)
    assert_equal [start_time, due_time], [issue.start_time, issue.due_time]
  end
end
