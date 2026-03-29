puts "Seeding departments..."
engineering = Department.find_or_create_by!(name: "Engineering")
marketing   = Department.find_or_create_by!(name: "Marketing")
operations  = Department.find_or_create_by!(name: "Operations")

puts "Seeding time-off types..."
vacation = TimeOffType.find_or_create_by!(name: "Vacation")  { |t| t.default_allowance = 20 }
sick     = TimeOffType.find_or_create_by!(name: "Sick")      { |t| t.default_allowance = 10 }
personal = TimeOffType.find_or_create_by!(name: "Personal")  { |t| t.default_allowance = 5 }

default_pw = "password123"

puts "Seeding admin..."
admin = User.find_or_create_by!(email: "admin@timeoff.dev") do |u|
  u.first_name = "Alice"
  u.last_name  = "Admin"
  u.password   = default_pw
  u.role       = :admin
  u.department = operations
end

puts "Seeding managers..."
mgr_eng = User.find_or_create_by!(email: "mgr.eng@timeoff.dev") do |u|
  u.first_name = "Bob"
  u.last_name  = "Builder"
  u.password   = default_pw
  u.role       = :manager
  u.department = engineering
end

mgr_mkt = User.find_or_create_by!(email: "mgr.mkt@timeoff.dev") do |u|
  u.first_name = "Carol"
  u.last_name  = "Marketing"
  u.password   = default_pw
  u.role       = :manager
  u.department = marketing
end

puts "Seeding employees..."
emp1 = User.find_or_create_by!(email: "dev1@timeoff.dev") do |u|
  u.first_name = "Dave"
  u.last_name  = "Developer"
  u.password   = default_pw
  u.role       = :employee
  u.department = engineering
  u.manager    = mgr_eng
end

emp2 = User.find_or_create_by!(email: "dev2@timeoff.dev") do |u|
  u.first_name = "Eve"
  u.last_name  = "Engineer"
  u.password   = default_pw
  u.role       = :employee
  u.department = engineering
  u.manager    = mgr_eng
end

emp3 = User.find_or_create_by!(email: "dev3@timeoff.dev") do |u|
  u.first_name = "Frank"
  u.last_name  = "Frontend"
  u.password   = default_pw
  u.role       = :employee
  u.department = engineering
  u.manager    = mgr_eng
end

emp4 = User.find_or_create_by!(email: "mkt1@timeoff.dev") do |u|
  u.first_name = "Grace"
  u.last_name  = "Growth"
  u.password   = default_pw
  u.role       = :employee
  u.department = marketing
  u.manager    = mgr_mkt
end

emp5 = User.find_or_create_by!(email: "mkt2@timeoff.dev") do |u|
  u.first_name = "Hank"
  u.last_name  = "Hype"
  u.password   = default_pw
  u.role       = :employee
  u.department = marketing
  u.manager    = mgr_mkt
end

puts "Seeding time-off requests..."
unless TimeOffRequest.exists?
  req1 = TimeOffRequest.create!(
    user: emp1, time_off_type: vacation,
    start_date: Date.current + 10.days, end_date: Date.current + 14.days,
    reason: "Family trip", status: :pending)

  req2 = TimeOffRequest.create!(
    user: emp4, time_off_type: personal,
    start_date: Date.current + 7.days, end_date: Date.current + 8.days,
    reason: "Moving day", status: :pending)

  req3 = TimeOffRequest.create!(
    user: emp2, time_off_type: vacation,
    start_date: Date.current + 20.days, end_date: Date.current + 25.days,
    reason: "Summer holiday", status: :approved,
    approver: mgr_eng, approved_at: 2.days.ago)
  Approval.create!(
    time_off_request: req3, approver: mgr_eng,
    previous_status: :pending, new_status: :approved,
    comment: "Approved — enjoy!")

  req4 = TimeOffRequest.create!(
    user: emp5, time_off_type: sick,
    start_date: Date.current + 3.days, end_date: Date.current + 4.days,
    reason: "Doctor appointment", status: :approved,
    approver: mgr_mkt, approved_at: 1.day.ago)
  Approval.create!(
    time_off_request: req4, approver: mgr_mkt,
    previous_status: :pending, new_status: :approved,
    comment: "Get well soon")

  req5 = TimeOffRequest.create!(
    user: emp3, time_off_type: vacation,
    start_date: Date.current + 12.days, end_date: Date.current + 18.days,
    reason: "Extended trip", status: :denied,
    approver: mgr_eng, approved_at: 3.days.ago)
  Approval.create!(
    time_off_request: req5, approver: mgr_eng,
    previous_status: :pending, new_status: :denied,
    comment: "Conflicts with sprint deadline — please reschedule")

  req6 = TimeOffRequest.create!(
    user: emp1, time_off_type: sick,
    start_date: Date.current + 30.days, end_date: Date.current + 31.days,
    reason: "Procedure follow-up", status: :approved,
    approver: admin, approved_at: 1.day.ago)
  Approval.create!(
    time_off_request: req6, approver: admin,
    previous_status: :pending, new_status: :approved,
    comment: "Admin approved")
end

puts "Seeding complete!"
puts "  Departments: #{Department.count}"
puts "  Users:       #{User.count} (admin: #{User.admin.count}, managers: #{User.manager.count}, employees: #{User.employee.count})"
puts "  TimeOffTypes: #{TimeOffType.count}"
puts "  Requests:     #{TimeOffRequest.count} (pending: #{TimeOffRequest.pending.count}, approved: #{TimeOffRequest.approved.count}, denied: #{TimeOffRequest.denied.count})"
puts "  Approvals:    #{Approval.count}"
