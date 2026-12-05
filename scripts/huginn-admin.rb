# Make, set again or remove a user of the project's Huginn, through the app's own `rails runner -` in a container of its
# own (a one-off of the same image, the same settings and database). Its input is this code, after three constants the
# plugin puts before it: NAME, ROLE (admin, user or remove) and PASSWORD, so no password is ever on a command line.
# Placed by the Huginn builder of the workspace in .webship-huginn/.
abort 'No user name.' unless defined?(NAME) && NAME.to_s.match?(/\A[a-z0-9][a-z0-9_-]{1,40}\z/)

if ROLE == 'remove'
  User.where(username: NAME).each(&:destroy)
  puts "removed #{NAME}"
  exit
end

abort 'The role must be admin or user.' unless %w[admin user].include?(ROLE)
abort 'No password (12 characters or more).' if PASSWORD.to_s.strip.length < 12
user = User.find_or_initialize_by(username: NAME)
user.email = "#{NAME}@example.com" if user.email.blank?
user.password = PASSWORD.strip
user.password_confirmation = PASSWORD.strip
user.invitation_code = User::INVITATION_CODES.first
user.admin = (ROLE == 'admin')
user.save!
puts "made #{NAME}"
