/* REXX */
numeric digits 15
/* Return a salted demo check without displaying the password. */
parse arg pw, salt
salt = strip(translate(salt, ' ', '00'x), 'B')
if datatype(salt, 'W') = 0 | length(salt) <> 6 then
  return 'BADSALT'
if strip(pw) = '' then return 'BADPW'
value = 7
prime = 999999937
do i = 1 to length(pw)
  charValue = c2d(substr(pw, i, 1))
  value = (value * 131 + charValue + salt) // prime
end
return right(value, 10, '0')
