# Security

authelia-pam decides whether a login succeeds: `pam_exec` or Home Assistant run it with a username and a password,
and let the user in when it exits with 0. Security issues are ways to make it exit with 0 without Authelia accepting
the password and allowing the user one-factor access to `--forwarded-host`, to make it accept another user's
credentials as someone else's, to leak the password (in its output, its errors, or anywhere but the request to
Authelia), to make it talk to a server whose certificate isn't valid, or to add lines to Home Assistant's metadata
with `--meta`.

Please report them privately, through
[GitHub's vulnerability reporting](https://github.com/nikarh/authelia-pam/security/advisories/new), not in a public
issue.
