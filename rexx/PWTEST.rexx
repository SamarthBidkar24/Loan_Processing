/* REXX */
/* Check password logic and record columns with fake values only. */
fakePw = 'TEST123'
otherPw = 'TEST124'
testId = NORMCRED('test0001', 'ID')
testSalt = '123456'
checkOne = PWCHECK(fakePw, testSalt)
checkTwo = PWCHECK(fakePw, testSalt)
checkSalt = PWCHECK(fakePw, '654321')
checkOther = PWCHECK(otherPw, testSalt)
testRec = left(testId, 8) || checkOne || testSalt || copies(' ', 56)

/* Parse the test line using OFFMENU's fixed column rules. */
readId = strip(substr(testRec, 1, 8), 'B')
readCheck = strip(substr(testRec, 9, 10), 'B')
readSalt = strip(substr(testRec, 19, 6), 'B')
layoutOk = readId = testId & readCheck = checkOne &,
  readSalt = testSalt & length(readCheck) = 10 & length(readSalt) = 6
checksOk = checkOne = checkTwo & checkOne <> checkSalt &,
  checkOne <> checkOther
if layoutOk & checksOk then say 'PASS'
else say 'FAIL'
exit 0
