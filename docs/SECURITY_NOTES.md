# Security Notes

## Demo official accounts

Official accounts are for a classroom demonstration only. The stored value
is a salted rolling checksum, not real password hashing. It is fast to guess
and does not protect an account from a determined attacker.

A real system should delegate sign-on to RACF or another external security
manager. If an application must store passwords, use a vetted salted slow
password hash with a per-account salt and approved cost settings. Never store
or print plaintext passwords. The REXX flow keeps a password only in its
input variable while it computes the check; the official data set contains
only the ten-digit check, six-digit salt, and official ID.

The audit data set stores timestamps, official IDs, application IDs, and
lookup results. It never stores passwords or OTP values.

## Full status report

The full report and CSV contain applicant names, loan amounts, verified
incomes, credit scores, statuses, and decision reasons. Keep both data sets
restricted to bank officials. They do not contain PANs, mobile numbers,
passwords, or OTPs. The report options are available only after an official
has logged in.

The requested LOGINFAIL result is nine characters, while the audit layout
assigns eight bytes to RESULT. The demo writes that token in columns 34-42
and keeps each audit record at 80 bytes; other result values fit in 34-41.
