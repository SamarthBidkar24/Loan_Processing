/* REXX */
/* Collect details, verify OTP, and save loan records. */
DEBUG = 0
TESTMODE = 0
/* 1 = show OTP on screen for testing only.
   Must be 0 for the demo and review. */
EXPSEC = 300 /* OTP lifetime in seconds */
COOLSEC = 30 /* Seconds before resend is allowed */
MAXTRY = 3 /* Wrong attempts allowed */
DEMOCASE = 0
/* 0 random, 1 approve, 2 KYC fail, 3 low score, 4 income mismatch, */
/* 5 amount over limit, 6 no bureau, 7 no KYC, 8 no income */
NUMERIC DIGITS 12
address ispexec
lnmenu = ''
address ispexec "VGET (LNMENU) PROFILE"
standalone = 1
if rc = 0 & lnmenu = 'Y' then standalone = 0
panelOwned = 0
execOwned = 0
if standalone = 1 then do
  address ispexec "LIBDEF ISPPLIB DATASET ID('Z86066.LOAN.PANELS')"
  if rc <> 0 then do
    say 'Could not attach applicant panels. RC=' rc
    exit 12
  end
  panelOwned = 1
  address tso "ALTLIB ACTIVATE APPLICATION(EXEC) " ||,
    "DATASET('Z86066.LOAN.REXX')"
  if rc <> 0 then do
    say 'Could not activate loan exec library. RC=' rc
    call cleanup_resources
    exit 12
  end
  execOwned = 1
end
nm = ''
pn = ''
mo = ''
ty = ''
amt = ''
inc = ''
errMsg = ''
curFld = 'NM'
debugShown = 0
otpFlag = 'N'
otpin = ''
otp = ''
otpShow = ''
otpActive = 'N'
ctrlHeld = 'N'

/* Display the form and read its values from the REXX variables. */
do forever
  "DISPLAY PANEL(APPFORM)"
  displayRc = rc
  if displayRc = 8 then do
    call cleanup_resources
    exit 0
  end
  if displayRc <> 0 then do
    say 'Application form display failed. RC=' displayRc
    call cleanup_resources
    exit 12
  end

  /* Replace null bytes and trim panel padding from every field. */
  nm = strip(translate(nm, ' ', '00'x), 'B')
  pn = strip(translate(pn, ' ', '00'x), 'B')
  mo = strip(translate(mo, ' ', '00'x), 'B')
  ty = strip(translate(ty, ' ', '00'x), 'B')
  amt = strip(translate(amt, ' ', '00'x), 'B')
  inc = strip(translate(inc, ' ', '00'x), 'B')
  nm = translate(nm)
  pn = translate(pn)
  ty = translate(ty)

  /* Show received field lengths once when debug is enabled. */
  if DEBUG = 1 & debugShown = 0 then do
    errMsg = 'DBG MO=(' || mo || ') LEN=' || length(mo) ||,
      ' PN LEN=' || length(pn) || ' AMT LEN=' || length(amt)
    debugShown = 1
    iterate
  end

  errMsg = ''
  curFld = 'NM'

  /* Check the applicant name first. */
  if nm = '' then do
    errMsg = 'NAME MUST NOT BE BLANK'
    curFld = 'NM'
    iterate
  end
  if verify(nm, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ ', 'N') <> 0 then do
    errMsg = 'NAME MUST CONTAIN LETTERS AND SPACES ONLY'
    curFld = 'NM'
    iterate
  end

  /* Check the PAN length and its letter and digit positions. */
  if length(pn) <> 10 then do
    errMsg = 'PAN MUST BE EXACTLY 10 CHARACTERS'
    curFld = 'PN'
    iterate
  end
  panStart = substr(pn, 1, 5)
  if verify(panStart, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ', 'N') <> 0 then do
    errMsg = 'PAN FORMAT MUST BE ABCDE1234F'
    curFld = 'PN'
    iterate
  end
  if datatype(substr(pn, 6, 4), 'W') <> 1 then do
    errMsg = 'PAN FORMAT MUST BE ABCDE1234F'
    curFld = 'PN'
    iterate
  end
  panEnd = substr(pn, 10, 1)
  if verify(panEnd, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ', 'N') <> 0 then do
    errMsg = 'PAN FORMAT MUST BE ABCDE1234F'
    curFld = 'PN'
    iterate
  end

  /* Check that mobile has ten digits and a valid first digit. */
  if length(mo) <> 10 then do
    errMsg = 'MOBILE MUST BE 10 DIGITS STARTING 6-9'
    curFld = 'MO'
    iterate
  end
  if verify(mo, '0123456789') <> 0 then do
    errMsg = 'MOBILE MUST BE 10 DIGITS STARTING 6-9'
    curFld = 'MO'
    iterate
  end
  if verify(substr(mo, 1, 1), '6789') <> 0 then do
    errMsg = 'MOBILE MUST BE 10 DIGITS STARTING 6-9'
    curFld = 'MO'
    iterate
  end

  /* Check that the loan type is one of the four supported codes. */
  if wordpos(ty, 'HL PL CL VL') = 0 then do
    errMsg = 'LOAN TYPE MUST BE HL PL CL OR VL'
    curFld = 'TY'
    iterate
  end

  /* Check the loan amount digits, length, and positive value. */
  if length(amt) < 1 | length(amt) > 8 then do
    errMsg = 'LOAN AMOUNT MUST BE 1 TO 8 DIGITS'
    curFld = 'AMT'
    iterate
  end
  if verify(amt, '0123456789') <> 0 then do
    errMsg = 'LOAN AMOUNT MUST CONTAIN DIGITS ONLY'
    curFld = 'AMT'
    iterate
  end
  if datatype(amt, 'W') <> 1 then do
    errMsg = 'LOAN AMOUNT MUST CONTAIN DIGITS ONLY'
    curFld = 'AMT'
    iterate
  end
  if amt = 0 then do
    errMsg = 'LOAN AMOUNT MUST BE GREATER THAN 0'
    curFld = 'AMT'
    iterate
  end

  /* Check annual income digits, length, and positive value. */
  if length(inc) < 1 | length(inc) > 8 then do
    errMsg = 'INCOME MUST BE 1 TO 8 DIGITS'
    curFld = 'INC'
    iterate
  end
  if verify(inc, '0123456789') <> 0 then do
    errMsg = 'INCOME MUST CONTAIN DIGITS ONLY'
    curFld = 'INC'
    iterate
  end
  if datatype(inc, 'W') <> 1 then do
    errMsg = 'INCOME MUST CONTAIN DIGITS ONLY'
    curFld = 'INC'
    iterate
  end
  if inc = 0 then do
    errMsg = 'INCOME MUST BE GREATER THAN 0'
    curFld = 'INC'
    iterate
  end

  /* Send an OTP and write its record to a new outbox member. */
  seedText = time('L')
  seedDigits = ''
  do seedPos = 1 to length(seedText)
    seedChar = substr(seedText, seedPos, 1)
    if verify(seedChar, '0123456789') = 0 then
      seedDigits = seedDigits || seedChar
  end
  otpSeed = right(seedDigits, 9, '0')
firstRandom = 1
  mask = copies('*', length(mo) - 4) || right(mo, 4)
  tryCount = 0
  call WRITEOUTBOX
  if sendOk <> 1 then do
    errMsg = writeError
    otp = ''
    otpShow = ''
    otpActive = 'N'
    call SETOTPSHOW
    "DISPLAY PANEL(OTPENTRY)"
    call cleanup_resources
    exit 12
  end

  /* Check user input until OTP is verified or the flow is cancelled. */
  do forever
    call SETOTPSHOW
    "DISPLAY PANEL(OTPENTRY)"
    displayRc = rc
    if displayRc = 8 then do
      otp = ''
      otpShow = ''
      otpActive = 'N'
      otpin = ''
      call cleanup_resources
      exit 0
    end
    if displayRc <> 0 then do
      otp = ''
      otpShow = ''
      otpActive = 'N'
      otpin = ''
      call cleanup_resources
      exit 12
    end

    otpin = strip(translate(otpin, ' ', '00'x), 'B')
    otpin = translate(otpin)
    nowSec = time('S')
    elapsed = nowSec - lastSend
    if elapsed < 0 then elapsed = elapsed + 86400

    if otpin = 'R' then do
      if elapsed < COOLSEC then do
        waitSec = COOLSEC - elapsed
        errMsg = 'WAIT ' || waitSec || ' SECONDS BEFORE RESEND'
        otpin = ''
        iterate
      end
      call WRITEOUTBOX
      if sendOk <> 1 then do
        errMsg = writeError
        otp = ''
        otpShow = ''
        otpActive = 'N'
        call SETOTPSHOW
        "DISPLAY PANEL(OTPENTRY)"
        call cleanup_resources
        exit 12
      end
      tryCount = 0
      errMsg = 'OTP RESENT'
      otpin = ''
      iterate
    end

    if elapsed > EXPSEC then do
      errMsg = 'OTP EXPIRED - TYPE R TO RESEND'
      otp = ''
      otpShow = ''
      otpActive = 'N'
      otpin = ''
      iterate
    end

    if length(otpin) <> 6 | verify(otpin, '0123456789') <> 0 then do
      errMsg = 'ENTER THE 6 DIGIT OTP'
      otpin = ''
      iterate
    end

    if otpin <> otp then do
      tryCount = tryCount + 1
      otpin = ''
      if tryCount >= MAXTRY then do
        errMsg = 'TOO MANY ATTEMPTS - APPLICATION CANCELLED'
        otp = ''
        otpShow = ''
        otpActive = 'N'
        call SETOTPSHOW
        "DISPLAY PANEL(OTPENTRY)"
        call cleanup_resources
        exit 0
      end
      leftTry = MAXTRY - tryCount
      errMsg = 'WRONG OTP - ' || leftTry || ' ATTEMPTS LEFT'
      iterate
    end

    /* Clear the one-use OTP as soon as it is accepted. */
    otp = ''
    otpShow = ''
    otpActive = 'N'
    otpin = ''
    otpFlag = 'Y'
    call SAVEAPPLICATION
    call cleanup_resources
    exit saveRc
  end
end

/* Create a fresh OTP and write its fixed-width outbox record. */
WRITEOUTBOX:
sendOk = 0
writeError = ''
otpActive = 'N'
if firstRandom = 1 then do
  otp = random(1, 9, otpSeed) * 100000
  firstRandom = 0
end
else otp = random(1, 9) * 100000
otp = otp + random(0, 99999)
otp = right(otp, 6, '0')
otpShow = ''

writeTry = 0
do while writeTry < 3
  writeTry = writeTry + 1
  timeText = time('N')
  hhmmss = substr(timeText, 1, 2) || substr(timeText, 4, 2) ||,
    substr(timeText, 7, 2)
  memberName = 'R' || hhmmss || random(0, 9)
  memberDsn = 'Z86066.OTP.OUTBOX(' || memberName || ')'
  quotedDsn = "'" || memberDsn || "'"
  memberState = sysdsn(quotedDsn)
  if memberState = 'OK' then iterate
  if memberState <> 'MEMBER NOT FOUND' then do
    writeError = 'OTP OUTBOX DATA SET NOT AVAILABLE'
    return
  end

  allocCmd = "ALLOC FI(OTPOUT) DA('" || memberDsn || "') SHR REUSE"
  address tso allocCmd
  allocRc = rc
  if allocRc <> 0 then do
    memberState = sysdsn(quotedDsn)
    if memberState = 'OK' then iterate
    writeError = 'OTP OUTBOX ALLOCATION FAILED'
    return
  end

  stampTime = time('N')
  stampDate = date('S')
  timeStamp = stampDate || substr(stampTime, 1, 2) ||,
    substr(stampTime, 4, 2) || substr(stampTime, 7, 2)
  outRec.1 = left(memberName, 8) || left(mo, 10) || otp ||,
    timeStamp || copies(' ', 42)
  address tso "EXECIO 1 DISKW OTPOUT (STEM OUTREC. FINIS"
  writeRc = rc
  outRec.1 = ''
  address tso "FREE FI(OTPOUT)"
  freeRc = rc
  if writeRc <> 0 then do
    writeError = 'OTP OUTBOX WRITE FAILED'
    return
  end
  if freeRc <> 0 then do
    writeError = 'OTP OUTBOX FREE FAILED'
    return
  end
  lastSend = time('S')
  sendOk = 1
  otpActive = 'Y'
  return
end
writeError = 'OTP OUTBOX MEMBER RETRIES EXHAUSTED'
return

/* Show the OTP only for an active test-mode request. */
SETOTPSHOW:
otpShow = ''
if TESTMODE = 1 & otpActive = 'Y' then
  otpShow = 'TEST MODE OTP: ' || otp
return

/* Get the next application number while holding the control file. */
SAVEAPPLICATION:
saveRc = 12
if DEMOCASE < 0 | DEMOCASE > 8 then do
  saveError = 'INVALID DEMOCASE SETTING'
  call STOPWITHCTRL
  return
end

ctrlTry = 0
ctrlRc = 12
do while ctrlTry < 5
  ctrlTry = ctrlTry + 1
  address tso "ALLOC FI(CTRL) DA('Z86066.LOAN.CTRL') OLD REUSE"
  ctrlRc = rc
  if ctrlRc = 0 then do
    ctrlHeld = 'Y'
    leave
  end
  if ctrlTry < 5 then do
    waitStart = time('S')
    do forever
      waitNow = time('S')
      waitDiff = waitNow - waitStart
      if waitDiff < 0 then waitDiff = waitDiff + 86400
      if waitDiff >= 1 then leave
    end
  end
end
if ctrlRc <> 0 then do
  saveError = 'SYSTEM BUSY - TRY AGAIN'
  call STOPWITHCTRL
  return
end

ctrlIn. = ''
address tso "EXECIO 1 DISKRU CTRL (STEM CTRLIN."
ctrlRc = rc
if ctrlRc <> 0 then do
  saveError = 'CONTROL COUNTER READ FAILED'
  call STOPWITHCTRL
  return
end
ctrlValue = strip(translate(ctrlIn.1, ' ', '00'x), 'B')
if length(ctrlValue) <> 6 |,
    verify(ctrlValue, '0123456789') <> 0 then do
  saveError = 'CONTROL COUNTER MUST BE SIX DIGITS'
  call STOPWITHCTRL
  return
end
ctrlNum = ctrlValue + 1
if ctrlNum > 999999 then do
  saveError = 'APPLICATION NUMBER LIMIT REACHED'
  call STOPWITHCTRL
  return
end
ctrlIn.1 = right(ctrlNum, 6, '0')
address tso "EXECIO 1 DISKW CTRL (STEM CTRLIN. FINIS"
ctrlRc = rc
if ctrlRc <> 0 then do
  saveError = 'CONTROL COUNTER WRITE FAILED'
  call STOPWITHCTRL
  return
end
appId = 'LN' || right(ctrlNum, 6, '0')

/* Choose deterministic or random demo reference values. */
kycStatus = 'V'
scoreValue = random(700, 820)
verifiedValue = inc
sourceCode = substr('STB', random(1, 3), 1)
writeKyc = 'Y'
writeBureau = 'Y'
writeIncome = 'Y'
select
  when DEMOCASE = 0 then do
    scoreValue = random(550, 850)
    if random(1, 10) = 1 then kycStatus = 'N'
    if random(1, 10) = 1 then do
      percentValue = random(40, 60)
      verifiedValue = (inc * percentValue) % 100
    end
    else do
      percentValue = random(0, 10)
      incomeChange = (inc * percentValue) % 100
      if random(1, 2) = 1 then
        verifiedValue = inc + incomeChange
      else verifiedValue = inc - incomeChange
    end
    if verifiedValue < 1 then verifiedValue = 1
  end
  when DEMOCASE = 1 then nop
  when DEMOCASE = 2 then kycStatus = 'N'
  when DEMOCASE = 3 then scoreValue = random(500, 640)
  when DEMOCASE = 4 then do
    verifiedValue = (inc * 45) % 100
    if verifiedValue < 1 then verifiedValue = 1
  end
  when DEMOCASE = 5 then nop
  when DEMOCASE = 6 then writeBureau = 'N'
  when DEMOCASE = 7 then writeKyc = 'N'
  when DEMOCASE = 8 then writeIncome = 'N'
  otherwise nop
end

today = date('S')
if writeKyc = 'Y' then do
  outDD = 'KYCO'
  outDSN = 'Z86066.LOAN.KYC'
  outRecord = appId || left(pn, 10) || kycStatus || today ||,
    copies(' ', 53)
  call WRITEFILE
  if outRc <> 0 then do
    saveError = outError
    call STOPWITHCTRL
    return
  end
end
if writeBureau = 'Y' then do
  outDD = 'BURO'
  outDSN = 'Z86066.LOAN.BUREAU'
  outRecord = appId || left(pn, 10) ||,
    right(scoreValue, 3, '0') || today || copies(' ', 51)
  call WRITEFILE
  if outRc <> 0 then do
    saveError = outError
    call STOPWITHCTRL
    return
  end
end
if writeIncome = 'Y' then do
  outDD = 'INCO'
  outDSN = 'Z86066.LOAN.INCOME'
  outRecord = appId || left(pn, 10) ||,
    right(verifiedValue, 8, '0') || sourceCode || copies(' ', 53)
  call WRITEFILE
  if outRc <> 0 then do
    saveError = outError
    call STOPWITHCTRL
    return
  end
end

/* Write the application last so it has its references first. */
outDD = 'APPO'
outDSN = 'Z86066.LOAN.APPL'
outRecord = appId || left(nm, 20) || left(pn, 10) ||,
  left(ty, 2) || right(amt, 8, '0') || right(inc, 8, '0') ||,
  left(mo, 10) || 'Y' || copies(' ', 33)
call WRITEFILE
if outRc <> 0 then do
  saveError = outError
  call STOPWITHCTRL
  return
end

/* Release the number lock after all data files are written. */
address tso "FREE FI(CTRL)"
ctrlFreeRc = rc
if ctrlFreeRc <> 0 then do
  saveError = 'APPLICATION SAVED - CONTROL FREE FAILED'
  call STOPWITHCTRL
  return
end
ctrlHeld = 'N'

/* Submit the batch and capture its JES job number. */
jobId = 'NOT SUBMITTED'
x = outtrap('SUB.')
address tso "SUBMIT 'Z86066.JCL(LOANRUN)'"
submitRc = rc
x = outtrap('OFF')
if submitRc = 0 then do
  do submitIdx = 1 to sub.0
    if pos('SUBMITTED', translate(sub.submitIdx)) > 0 then do
      parse var sub.submitIdx . '(' jobId ')' .
      jobId = strip(jobId)
      leave
    end
  end
end

/* Show the application number and batch job on the panel. */
appNo = appId
address ispexec
"DISPLAY PANEL(CONFIRM)"
confirmRc = rc
otp = ''
otpShow = ''
otpActive = 'N'
otpin = ''
if confirmRc <> 0 & confirmRc <> 8 then do
  say 'APPLICATION SAVED, BUT CONFIRM PANEL FAILED'
  saveRc = 12
  call cleanup_resources
  return
end
saveRc = 0
call cleanup_resources
return

/* Append one fixed-width reference or application record. */
WRITEFILE:
outRc = 12
outError = 'ALLOC FAILED: ' || outDSN
allocText = "ALLOC FI(" || outDD || ") DA('" || outDSN ||,
  "') MOD REUSE"
allocTry = 0
allocRc = 12
do while allocTry < 10
  allocTry = allocTry + 1
  address tso allocText
  allocRc = rc
  if allocRc = 0 then leave
  if allocTry < 10 then do
    waitStart = time('S')
    do forever
      waitNow = time('S')
      waitDiff = waitNow - waitStart
      if waitDiff < 0 then waitDiff = waitDiff + 86400
      if waitDiff >= 2 then leave
    end
  end
end
if allocRc <> 0 then do
  outError = 'SYSTEM BUSY - TRY AGAIN'
  return
end
outData.1 = outRecord
execText = 'EXECIO 1 DISKW ' || outDD || ' (STEM OUTDATA. FINIS'
address tso execText
execRc = rc
address tso 'FREE FI(' || outDD || ')'
freeRc = rc
if execRc <> 0 then do
  outError = 'WRITE FAILED: ' || outDSN
end
if freeRc <> 0 then do
  if execRc = 0 then outError = 'FREE FAILED: ' || outDSN
  else outError = outError || ' AND FREE FAILED'
  return
end
if execRc <> 0 then return
outRc = 0
return

/* Release the counter lock and report a save failure. */
STOPWITHCTRL:
if ctrlHeld = 'Y' then do
  address tso "FREE FI(CTRL)"
  ctrlFreeRc = rc
  ctrlHeld = 'N'
  if ctrlFreeRc <> 0 then
    saveError = saveError || ' CONTROL FILE FREE FAILED'
end
address ispexec
errMsg = saveError
curFld = 'NM'
"DISPLAY PANEL(APPFORM)"
otp = ''
otpShow = ''
otpActive = 'N'
otpin = ''
return

/* Remove only resources attached by this direct exec run. */
cleanup_resources:
if execOwned = 1 then do
  address tso "ALTLIB DEACTIVATE APPLICATION(EXEC)"
  if rc <> 0 then say 'ALTLIB cleanup failed. RC=' rc
end
if panelOwned = 1 then do
  address ispexec "LIBDEF ISPPLIB"
  if rc <> 0 then say 'Panel library cleanup failed. RC=' rc
end
return
