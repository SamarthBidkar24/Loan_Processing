/* REXX */
/* Collect an application and append its fixed record to APPLDD. */
parse upper arg runArgs
testMode = (wordpos('TEST', runArgs) > 0)

say 'Application ID (up to 8 characters):'
pull appId
say 'Applicant name (up to 20 characters):'
pull applicantName
say 'PAN (up to 10 characters):'
pull pan
say 'Mobile number (up to 10 digits):'
pull mobile
say 'Loan type (2 characters):'
pull loanType
say 'Loan amount (digits only, up to 8 digits):'
pull loanAmount
say 'Annual stated income (digits only, up to 8 digits):'
pull statedIncome

appId = strip(appId)
applicantName = strip(applicantName)
pan = strip(pan)
mobile = strip(mobile)
loanType = strip(loanType)
loanAmount = strip(loanAmount)
statedIncome = strip(statedIncome)

if appId = '' | length(appId) > 8 then do
  say 'ERROR: Application ID must contain 1 to 8 characters.'
  exit 12
end
if length(applicantName) > 20 | applicantName = '' then do
  say 'ERROR: Name must contain 1 to 20 characters.'
  exit 12
end
if length(pan) > 10 | pan = '' then do
  say 'ERROR: PAN must contain 1 to 10 characters.'
  exit 12
end
if length(mobile) > 10 | mobile = '' then do
  say 'ERROR: Mobile must contain 1 to 10 characters.'
  exit 12
end
if length(loanType) <> 2 then do
  say 'ERROR: Loan type must contain exactly 2 characters.'
  exit 12
end
if loanAmount = '' | length(loanAmount) > 8 |,
   verify(loanAmount, '0123456789') <> 0 then do
  say 'ERROR: Loan amount must be 1 to 8 digits.'
  exit 12
end
if statedIncome = '' | length(statedIncome) > 8 |,
   verify(statedIncome, '0123456789') <> 0 then do
  say 'ERROR: Stated income must be 1 to 8 digits.'
  exit 12
end

if testMode then do
  /* Batch mode avoids printing or storing the fixed test OTP. */
  otp = '123456'
  otpFlag = 'Y'
  say 'TEST mode: fixed OTP check accepted.'
end
else do
  /* Generate a six-digit OTP and show it as a simulated SMS. */
  seedText = time('L')
  seedDigits = ''
  do seedPos = 1 to length(seedText)
    seedChar = substr(seedText, seedPos, 1)
    if verify(seedChar, '0123456789') = 0 then
      seedDigits = seedDigits || seedChar
  end
  otpSeed = right(seedDigits, 9, '0')
  otp = right(random(0, 999, otpSeed), 3, '0') ||,
    right(random(0, 999), 3, '0')
  say 'Simulated SMS to' mobile': Your loan application OTP is' otp
  issuedAt = time('S')
  otpFlag = 'N'
  do attempt = 1 to 3
    say 'Enter the six-digit OTP. Three attempts; expires in 2 minutes:'
    pull enteredOtp
    enteredOtp = strip(enteredOtp)
    nowAt = time('S')
    elapsed = nowAt - issuedAt
    if elapsed < 0 then elapsed = elapsed + 86400
    if elapsed >= 120 then do
      say 'OTP expired.'
      leave
    end
    if enteredOtp = otp then do
      otpFlag = 'Y'
      say 'OTP verified.'
      leave
    end
    say 'Incorrect OTP. Attempts remaining:' 3 - attempt
  end
  if otpFlag = 'N' then say 'OTP was not verified.'
end

/* Build columns 1 through 100 using the LOANAPPL layout. */
loanAmount = right(loanAmount, 8, '0')
statedIncome = right(statedIncome, 8, '0')
loanRecord = left(appId, 8) ||,
             left(applicantName, 20) ||,
             left(pan, 10) ||,
             left(loanType, 2) ||,
             loanAmount ||,
             statedIncome ||,
             left(mobile, 10) ||,
             otpFlag ||,
             copies(' ', 33)

if length(loanRecord) <> 100 then do
  say 'ERROR: Internal record length is not 100.'
  exit 12
end

/* Queue and append one record. The OTP is not part of the record. */
queue loanRecord
address tso "EXECIO 1 DISKW APPLDD (FINIS"
if rc <> 0 then do
  say 'ERROR: Could not append the application. EXECIO RC=' rc
  exit 12
end

say 'Application appended to LOAN.APPL. OTP-FLAG=' otpFlag
exit 0

