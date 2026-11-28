/* REXX */
/* Authenticate an official and show application status searches. */
LOGDEBUG = 0
METHOD = 'DECIDED'
address ispexec
address ispexec "CONTROL ERRORS CANCEL"
if rc <> 0 then do
  say 'ISPF CONTROL SETUP FAILED. RC=' rc
  return 12
end
lnmenu = ''
address ispexec "VGET (LNMENU) PROFILE"
vgetRc = rc
if vgetRc <> 0 & vgetRc <> 8 then do
  say 'ISPF PROFILE READ FAILED. RC=' vgetRc
  return 12
end
standalone = 1
if vgetRc = 0 & lnmenu = 'Y' then standalone = 0
panelOwned = 0
execOwned = 0
if standalone = 1 then do
  address ispexec "LIBDEF ISPPLIB DATASET ID('Z86066.LOAN.PANELS')"
  if rc <> 0 then do
    say 'Could not attach official panels. RC=' rc
    return 12
  end
  panelOwned = 1
  address tso "ALTLIB ACTIVATE APPLICATION(EXEC) " ||,
    "DATASET('Z86066.LOAN.REXX')"
  if rc <> 0 then do
    say 'Could not activate loan exec library. RC=' rc
    call cleanup_resources
    return 12
  end
  execOwned = 1
end
oid = ''
pw = ''
errmsg = ''
loggedIn = 0
authErr = ''
do tries = 1 to 3
  "DISPLAY PANEL(OFFLOGIN)"
  dispRc = rc
  if LOGDEBUG = 1 then call log_debug 'LOGIN-DISPLAY',
    'RC=' || dispRc
  if dispRc = 8 then do
    call clear_all
    call cleanup_resources
    return
  end
  if dispRc >= 12 then do
    say 'PANEL ERROR OFFLOGIN RC=' dispRc
    call clear_all
    call cleanup_resources
    return 12
  end
  oid = NORMCRED(oid, 'ID')
  pw = NORMCRED(pw, 'PW')
  pwLen = length(pw)
  call find_official
  pw = ''
  if LOGDEBUG = 1 then call set_debug
  if authErr <> '' then do
    if LOGDEBUG <> 1 then errmsg = authErr
    "DISPLAY PANEL(OFFLOGIN)"
    dispRc = rc
    if dispRc = 8 then do
      call clear_all
      call cleanup_resources
      return
    end
    if dispRc >= 12 then say 'PANEL ERROR OFFLOGIN RC=' dispRc
    call clear_all
    call cleanup_resources
    return 12
  end
  if authOk = 1 then do
    if LOGDEBUG = 1 then do
      call set_debug
      "DISPLAY PANEL(OFFLOGIN)"
      dispRc = rc
      if dispRc = 8 then do
        call clear_all
        call cleanup_resources
        return
      end
      if dispRc >= 12 then say 'PANEL ERROR OFFLOGIN RC=' dispRc
    end
    loggedIn = 1
    leave
  end
  call audit_login
  pw = ''
  if LOGDEBUG <> 1 then errmsg = 'INVALID ID OR PASSWORD'
end
if loggedIn = 0 then do
  errmsg = 'TOO MANY ATTEMPTS - ACCESS LOCKED'
  "DISPLAY PANEL(OFFLOGIN)"
  dispRc = rc
  if dispRc = 8 then do
    call clear_all
    call cleanup_resources
    return
  end
  if dispRc >= 12 then say 'PANEL ERROR OFFLOGIN RC=' dispRc
  call clear_all
  call cleanup_resources
  return
end

/* Show options only after the official has logged in. */
menuMsg = ''
do forever
  opt = ''
  errmsg = menuMsg
  menuMsg = ''
  call report_freshness
  "DISPLAY PANEL(OFFOPT)"
  dispRc = rc
  if dispRc = 8 then leave
  if dispRc >= 12 then do
    say 'PANEL ERROR OFFOPT RC=' dispRc
    leave
  end
  opt = translate(strip(translate(opt, ' ', '00'x), 'B'))
  select
    when opt = '1' then call search_flow
    when opt = '2' then call submit_report
    when opt = '3' then call browse_report
    when opt = '4' then call show_download
    when opt = 'X' then leave
    otherwise menuMsg = 'INVALID OPTION'
  end
end
call clear_all
call cleanup_resources
return

/* Compare the report total with the current decision file. */
report_freshness:
rtime = 'UNKNOWN'
rptn = 'N/A'
decn = 'N/A'
fmsg = 'NO REPORT YET'
reportCount = ''
address tso "ALLOC FI(RPTIN) DA('Z86066.LOAN.REPORT') SHR REUSE"
if rc <> 0 then return
address tso "EXECIO * DISKR RPTIN (STEM RPT. FINIS"
readRc = rc
address tso "FREE FI(RPTIN)"
freeRc = rc
if readRc <> 0 | freeRc <> 0 then do
  fmsg = 'REPORT STATUS UNAVAILABLE'
  return
end
if RPT.0 = 0 then return
do rIx = 1 to RPT.0
  if pos('RUN DATE ', RPT.rIx) > 0 then do
    timePos = pos('TIME ', RPT.rIx)
    if timePos > 0 then rtime = substr(RPT.rIx, timePos + 5, 6)
  end
  totalPos = pos('TOTAL APPLICATIONS:', RPT.rIx)
  if totalPos > 0 then do
    reportCount = strip(substr(RPT.rIx, totalPos + 19))
    reportCount = translate(reportCount, ' ', ',')
    reportCount = space(reportCount, 0)
  end
end
if reportCount = '' | datatype(reportCount, 'W') = 0 then do
  fmsg = 'REPORT TOTALS NOT FOUND - USE OPTION 2'
  return
end
rptn = reportCount
address tso "ALLOC FI(DECIN) DA('Z86066.LOAN.DECIDED') SHR REUSE"
if rc <> 0 then do
  fmsg = 'DECIDED COUNT UNAVAILABLE'
  return
end
address tso "EXECIO * DISKR DECIN (STEM DEC. FINIS"
readRc = rc
address tso "FREE FI(DECIN)"
freeRc = rc
if readRc <> 0 | freeRc <> 0 then do
  fmsg = 'DECIDED COUNT UNAVAILABLE'
  return
end
decn = DEC.0
fmsg = ''
if reportCount <> decn then
  fmsg = 'REPORT OUT OF DATE - USE OPTION 2'
return

/* Run the existing application search flow. */
search_flow:
searchMsg = ''
do forever
  appid = ''
  errmsg = searchMsg
  searchMsg = ''
  "DISPLAY PANEL(OFFSRCH)"
  dispRc = rc
  if LOGDEBUG = 1 then call log_debug 'SEARCH-DISPLAY',
    'RC=' || dispRc
  if dispRc = 8 then leave
  if dispRc >= 12 then do
    errmsg = 'PANEL ERROR OFFSRCH RC=' || dispRc
    searchMsg = errmsg
    iterate
  end
  appid = translate(strip(translate(appid, ' ', '00'x), 'B'))
  if LOGDEBUG = 1 then call log_debug 'TYPED-APPID', appid
  if length(appid) <> 8 | substr(appid, 1, 2) <> 'LN' |,
    verify(substr(appid, 3, 6), '0123456789') <> 0 then do
    if LOGDEBUG = 1 then call log_debug 'FORMAT-CHECK', 'fail'
    errmsg = 'ENTER NUMBER LIKE LN000101'
    iterate
  end
  if LOGDEBUG = 1 then call log_debug 'FORMAT-CHECK', 'ok'
  if LOGDEBUG = 1 then call log_debug 'LOOKUP START',
    'METHOD=' || METHOD
  call lookup_app
  res = lookResult
  if res = '' then do
    res = 'ERROR'
    lookupStep = 'NO LOOKUP RESULT'
    lookupRc = 12
  end
  if LOGDEBUG = 1 then call log_debug 'LOOKUP END',
    'RESULT=' || res
  if LOGDEBUG = 1 then call log_debug 'LENGTHS',
    'NAME=' || length(sname) || ' STATUS=' || length(sstat)
  call audit_lookup
  appno = appid
  smsg = ''
  if res = 'PENDING' then
    smsg = 'PENDING PROCESSING - TRY AGAIN SHORTLY'
  if res = 'NOTFOUND' then smsg = 'APPLICATION NOT FOUND'
  if res = 'ERROR' then
    smsg = 'LOOKUP ERROR ' || lookupStep || ' RC ' || lookupRc
  if res <> 'FOUND' & smsg = '' then
    smsg = 'LOOKUP ERROR ' || lookupStep || ' RC ' || lookupRc
  if res <> 'FOUND' & smsg = '' then
    smsg = 'LOOKUP ERROR ' || lookupStep || ' RC ' || lookupRc
  "DISPLAY PANEL(STATUS)"
  dispRc = rc
  if LOGDEBUG = 1 then call log_debug 'STATUS-DISPLAY',
    'RC=' || dispRc
  if dispRc = 8 then leave
  if dispRc >= 12 then do
    searchMsg = 'PANEL ERROR STATUS RC=' || dispRc
    iterate
  end
end
return

/* Submit the report job, audit it, and show the captured job id. */
submit_report:
reportId = 'NOT SUBMITTED'
x = outtrap('SUB.')
address tso "SUBMIT 'Z86066.LOAN.JCL(LOANRPT)'"
subRc = rc
x = outtrap('OFF')
if subRc = 0 then do
  do subIx = 1 to sub.0
    if pos('SUBMITTED', translate(sub.subIx)) > 0 then do
      pLeft = pos('(', sub.subIx)
      pRight = pos(')', sub.subIx, pLeft + 1)
      if pLeft > 0 & pRight > pLeft then
        reportId = substr(sub.subIx, pLeft + 1, pRight - pLeft - 1)
      leave
    end
  end
end
if reportId = '' then reportId = 'NOT SUBMITTED'
appid = copies(' ', 8)
res = 'REPORT'
call write_audit
if reportId = 'NOT SUBMITTED' then do
  msg = 'REPORT JOB NOT SUBMITTED'
  msg2 = ''
  msg3 = ''
end
else do
  msg = 'Report job ' || reportId || ' submitted.'
  msg2 = 'Use option 3 in about 30 seconds.'
  msg3 = 'The report header shows the run time.'
end
"DISPLAY PANEL(RPTMSG)"
dispRc = rc
if dispRc >= 12 then say 'PANEL ERROR RPTMSG RC=' dispRc
return

/* Open the latest report in the ISPF browse service. */
browse_report:
address ispexec "BROWSE DATASET('Z86066.LOAN.REPORT')"
browseRc = rc
if browseRc <> 0 & browseRc <> 8 then do
  msg = 'NO REPORT YET - USE OPTION 2'
  "DISPLAY PANEL(RPTMSG)"
  dispRc = rc
  if dispRc >= 12 then say 'PANEL ERROR RPTMSG RC=' dispRc
end
return

/* Show fixed download instructions and return to the option menu. */
show_download:
"DISPLAY PANEL(DOWNLOAD)"
dispRc = rc
if dispRc >= 12 then say 'PANEL ERROR DOWNLOAD RC=' dispRc
if dispRc = 8 then return
return

/* Remove only panel and exec libraries attached by this exec. */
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

/* Write one safe trace line when diagnostics are enabled. */
log_debug:
dbgNow = time('N')
dbgTime = substr(dbgNow, 1, 2) || substr(dbgNow, 4, 2)
dbgTime = dbgTime || substr(dbgNow, 7, 2)
dbgRec = left(dbgTime || ' ' || arg(1) || ' ' || arg(2), 80)
address tso "ALLOC FI(DBGOUT) DA('Z86066.LOAN.DEBUG') MOD REUSE"
if rc = 0 then do
  queue dbgRec
  address tso "EXECIO 1 DISKW DBGOUT (FINIS"
  writeRc = rc
  address tso "FREE FI(DBGOUT)"
end
return

/* Search the selected file and fill shared result fields. */
lookup_app:
lookResult = 'NOTFOUND'
sname = ''
stype = ''
samt = ''
svinc = ''
sscore = ''
sstat = ''
sreason = ''
lookupStep = ''
lookupRc = 0
recs = 0
decOpen = 0
applOpen = 0
vsamOpen = 0
ctlOpen = 0
outOpen = 0
tmpOpen = 0

if METHOD = 'DECIDED' then do
  address tso "ALLOC FI(DECIN) DA('Z86066.LOAN.DECIDED') SHR REUSE"
  lookupRc = rc
  if lookupRc <> 0 then do
    lookupStep = 'ALLOC DECIDED'
    lookResult = 'ERROR'
    return
  end
  decOpen = 1
  address tso "EXECIO * DISKR DECIN (STEM DEC. FINIS"
  lookupRc = rc
  if lookupRc <> 0 then do
    lookupStep = 'READ DECIDED'
    lookResult = 'ERROR'
    signal lookup_cleanup
  end
  recs = dec.0
  address tso "FREE FI(DECIN)"
  lookupRc = rc
  decOpen = 0
  if lookupRc <> 0 then do
    lookupStep = 'FREE DECIDED'
    lookResult = 'ERROR'
    signal lookup_cleanup
  end
  do lookupIx = 1 to dec.0
    if substr(dec.lookupIx, 1, 8) = appid then do
      recordText = dec.lookupIx
      call parse_decided_record
      lookResult = 'FOUND'
      leave
    end
  end
end
else if METHOD = 'VSAM' then do
  timeDigits = time('S')
  stampBase = right(date('S'), 2) || right(timeDigits, 3, '0')
  tempReady = 0
  do tempTry = 0 to 99 while tempReady = 0
    stamp = stampBase || right(tempTry, 2, '0')
    tempBase = 'Z86066.STAT.T' || stamp
    ctlDsn = tempBase || '.CTL'
    outDsn = tempBase || '.OUT'
    tmpDsn = tempBase || '.REC'
    address tso "ALLOC FI(SYSIN) DA('"ctlDsn"') NEW SPACE(1,1)",
      "TRACKS RECFM(F B) LRECL(80) BLKSIZE(0)"
    lookupRc = rc
    if lookupRc = 0 then do
      ctlOpen = 1
      tempReady = 1
    end
  end
  if tempReady = 0 then do
    lookupStep = 'ALLOC SYSIN'
    lookResult = 'ERROR'
    return
  end
  address tso "ALLOC FI(SYSPRINT) DA('"outDsn"') NEW SPACE(1,1)",
    "TRACKS RECFM(F B A) LRECL(121) BLKSIZE(0)"
  lookupRc = rc
  if lookupRc <> 0 then do
    lookupStep = 'ALLOC SYSPRINT'
    lookResult = 'ERROR'
    signal lookup_cleanup
  end
  outOpen = 1
  address tso "ALLOC FI(TMPOUT) DA('"tmpDsn"') NEW SPACE(1,1)",
    "TRACKS RECFM(F B) LRECL(80) BLKSIZE(0)"
  lookupRc = rc
  if lookupRc <> 0 then do
    lookupStep = 'ALLOC TMPOUT'
    lookResult = 'ERROR'
    signal lookup_cleanup
  end
  tmpOpen = 1
  address tso "ALLOC FI(VSAMIN) DA('Z86066.LOAN.VSAM') SHR REUSE"
  lookupRc = rc
  if lookupRc <> 0 then do
    lookupStep = 'ALLOC VSAM'
    lookResult = 'ERROR'
    signal lookup_cleanup
  end
  vsamOpen = 1
  queue " REPRO INFILE(VSAMIN) OUTFILE(TMPOUT) " ||,
    "FROMKEY('" || appid || "') TOKEY('" || appid || "')"
  address tso "EXECIO 1 DISKW SYSIN (FINIS"
  lookupRc = rc
  if lookupRc <> 0 then do
    lookupStep = 'WRITE SYSIN'
    lookResult = 'ERROR'
    signal lookup_cleanup
  end
  address tso "CALL *(IDCAMS)"
  idcamsRc = rc
  if idcamsRc <> 0 & idcamsRc <> 4 then do
    lookupRc = idcamsRc
    lookupStep = 'IDCAMS REPRO'
    lookResult = 'ERROR'
    signal lookup_cleanup
  end
  vsRec. = ''
  address tso "EXECIO 1 DISKR TMPOUT (STEM VSREC. FINIS"
  lookupRc = rc
  if lookupRc > 1 then do
    lookupStep = 'READ TMPOUT'
    lookResult = 'ERROR'
    signal lookup_cleanup
  end
  if vsRec.0 > 0 then do
    recs = 1
    recordText = vsRec.1
    call parse_decided_record
    lookResult = 'FOUND'
  end
  else recs = 0
end
else do
  lookupStep = 'BAD METHOD'
  lookupRc = 12
  lookResult = 'ERROR'
  return
end

if lookResult = 'NOTFOUND' then do
  address tso "ALLOC FI(APPLIN) DA('Z86066.LOAN.APPL') SHR REUSE"
  lookupRc = rc
  if lookupRc <> 0 then do
    lookupStep = 'ALLOC APPL'
    lookResult = 'ERROR'
    signal lookup_cleanup
  end
  applOpen = 1
  address tso "EXECIO * DISKR APPLIN (STEM APPL. FINIS"
  lookupRc = rc
  if lookupRc <> 0 then do
    lookupStep = 'READ APPL'
    lookResult = 'ERROR'
    signal lookup_cleanup
  end
  do lookupIx = 1 to appl.0
    if substr(appl.lookupIx, 1, 8) = appid then do
      lookResult = 'PENDING'
      leave
    end
  end
  recs = recs + appl.0
end
signal lookup_cleanup

/* Copy the fixed decision columns to the panel variables. */
parse_decided_record:
sname = strip(substr(recordText, 9, 20))
stype = strip(substr(recordText, 29, 2))
samt = strip(substr(recordText, 31, 8))
svinc = strip(substr(recordText, 39, 8))
sscore = strip(substr(recordText, 47, 3))
sstat = strip(substr(recordText, 50, 10))
sreason = strip(substr(recordText, 60, 20))
return

/* Release input files and delete every temporary file. */
lookup_cleanup:
if decOpen = 1 then do
  address tso "FREE FI(DECIN)"
  call check_free 'FREE DECIDED'
end
if applOpen = 1 then do
  address tso "FREE FI(APPLIN)"
  call check_free 'FREE APPL'
end
if vsamOpen = 1 then do
  address tso "FREE FI(VSAMIN)"
  call check_free 'FREE VSAM'
end
if ctlOpen = 1 then do
  address tso "FREE FI(SYSIN) DELETE"
  call check_free 'DELETE SYSIN'
end
if outOpen = 1 then do
  address tso "FREE FI(SYSPRINT) DELETE"
  call check_free 'DELETE SYSPRINT'
end
if tmpOpen = 1 then do
  address tso "FREE FI(TMPOUT) DELETE"
  call check_free 'DELETE TMPOUT'
end
return

/* Keep a cleanup error visible when no earlier error occurred. */
check_free:
if rc <> 0 & lookResult <> 'ERROR' then do
  lookResult = 'ERROR'
  lookupStep = arg(1)
  lookupRc = rc
end
return

/* Search the official file and compare the stored salted check. */
find_official:
authOk = 0
authErr = ''
idFound = 'N'
saltLen = 0
saltNum = 'N'
storedLen = 0
calcLen = 0
equalFlag = 'N'
storedCheck = ''
storedSalt = ''
address tso "ALLOC FI(OFFIN) DA('Z86066.LOAN.OFFICIAL') SHR REUSE"
if rc <> 0 then return
address tso "EXECIO * DISKR OFFIN (STEM offRec. FINIS"
readRc = rc
address tso "FREE FI(OFFIN)"
freeRc = rc
if readRc <> 0 | freeRc <> 0 then do
  authErr = 'OFFICIAL FILE READ FAILED'
  return
end
do ix = 1 to offRec.0
  if strip(substr(offRec.ix, 1, 8), 'B') = oid then do
    idFound = 'Y'
    storedCheck = strip(substr(offRec.ix, 9, 10), 'B')
    storedSalt = strip(substr(offRec.ix, 19, 6), 'B')
  end
end
saltLen = length(storedSalt)
storedLen = length(storedCheck)
if saltLen = 6 & verify(storedSalt, '0123456789') = 0 then
  saltNum = 'Y'
if idFound = 'Y' then do
  suppliedCheck = PWCHECK(pw, storedSalt)
  calcLen = length(suppliedCheck)
  if suppliedCheck = 'BADSALT' | suppliedCheck = 'BADPW' then do
    authErr = 'OFFICIAL CREDENTIAL DATA IS INVALID'
    return
  end
  if storedLen = 10 & calcLen = 10 &,
    verify(storedCheck, '0123456789') = 0 &,
    verify(suppliedCheck, '0123456789') = 0 then do
    if suppliedCheck = storedCheck then do
      authOk = 1
      equalFlag = 'Y'
    end
  end
end
suppliedCheck = ''
return

/* Show only safe credential diagnostics on the login message line. */
set_debug:
errmsg = 'IDFOUND=' || idFound || ' SALTLEN=' || saltLen ||,
  ' SALTNUM=' || saltNum || ' STOREDLEN=' || storedLen ||,
  ' CALCLEN=' || calcLen || ' EQUAL=' || equalFlag ||,
  ' PWLEN=' || pwLen
return

/* Append one login failure without including a password. */
audit_login:
appid = copies(' ', 8)
res = 'LOGINFAIL'
call write_audit
return

/* Append the result of each status lookup to the audit data set. */
audit_lookup:
call write_audit
return

/* Build the fixed audit record and append it. */
write_audit:
stamp = date('S') || translate(time('N'), '', ':')
auditRec = stamp || ' ' || left(oid, 8) || ' ' || left(appid, 8),
  || ' ' || left(res, 9) || copies(' ', 38)
address tso "ALLOC FI(AUDOUT) DA('Z86066.LOAN.AUDIT') MOD REUSE"
if rc = 0 then do
  queue auditRec
  address tso "EXECIO 1 DISKW AUDOUT (FINIS"
  address tso "FREE FI(AUDOUT)"
end
return

/* Clear panel and login values before returning to LOANMENU. */
clear_all:
oid = ''
pw = ''
storedCheck = ''
storedSalt = ''
appId = ''
nm = ''
ltype = ''
amt = ''
vinc = ''
score = ''
stat = ''
reason = ''
msg = ''
errmsg = ''
msg2 = ''
msg3 = ''
opt = ''
menuMsg = ''
reportId = ''
return
