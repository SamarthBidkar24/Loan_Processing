/* REXX */
/* Return one fixed-column status record to the caller. */
parse arg appId, method
method = translate(strip(method))
if method = '' then method = 'DECIDED'
appId = translate(strip(appId))
name = ''
ltype = ''
amt = ''
vinc = ''
score = ''
status = ''
reason = ''
lookResult = 'NOTFOUND'
errStep = ''
errRc = 0
recordText = ''
decOpen = 0
applOpen = 0
vsamOpen = 0
ctlOpen = 0
outOpen = 0
tmpOpen = 0
recs = 0

if method = 'DECIDED' then do
  address tso "ALLOC FI(DECIN) DA('Z86066.LOAN.DECIDED') SHR REUSE"
  errRc = rc
  if errRc <> 0 then do
    errStep = 'ALLOC DECIDED'
    lookResult = 'ERROR'
    signal cleanup
  end
  decOpen = 1
  address tso "EXECIO * DISKR DECIN (STEM DEC. FINIS"
  errRc = rc
  if errRc <> 0 then do
    errStep = 'READ DECIDED'
    lookResult = 'ERROR'
    signal cleanup
  end
  recs = dec.0
  address tso "FREE FI(DECIN)"
  errRc = rc
  decOpen = 0
  if errRc <> 0 then do
    errStep = 'FREE DECIDED'
    lookResult = 'ERROR'
    signal cleanup
  end
  do ix = 1 to dec.0
    if substr(dec.ix, 1, 8) = appId then do
      recordText = dec.ix
      lookResult = 'FOUND'
      call parse_record
      leave
    end
  end
end
else if method = 'VSAM' then do
  timeDigits = time('S')
  stampBase = right(date('S'), 2) || right(timeDigits, 3, '0')
  tempReady = 0
  do tempTry = 0 to 99 while tempReady = 0
    stamp = stampBase || right(tempTry, 2, '0')
    base = 'Z86066.STAT.T' || stamp
    ctlDs = base || '.CTL'
    outDs = base || '.OUT'
    tmpDs = base || '.REC'
    address tso "ALLOC FI(SYSIN) DA('"ctlDs"') NEW SPACE(1,1)",
      "TRACKS RECFM(F B) LRECL(80) BLKSIZE(0)"
    errRc = rc
    if errRc = 0 then do
      ctlOpen = 1
      tempReady = 1
    end
  end
  if tempReady = 0 then do
    errStep = 'ALLOC SYSIN'
    lookResult = 'ERROR'
    signal cleanup
  end
  address tso "ALLOC FI(SYSPRINT) DA('"outDs"') NEW SPACE(1,1)",
    "TRACKS RECFM(F B A) LRECL(121) BLKSIZE(0)"
  errRc = rc
  if errRc <> 0 then do
    errStep = 'ALLOC SYSPRINT'
    lookResult = 'ERROR'
    signal cleanup
  end
  outOpen = 1
  address tso "ALLOC FI(TMPOUT) DA('"tmpDs"') NEW SPACE(1,1)",
    "TRACKS RECFM(F B) LRECL(80) BLKSIZE(0)"
  errRc = rc
  if errRc <> 0 then do
    errStep = 'ALLOC TMPOUT'
    lookResult = 'ERROR'
    signal cleanup
  end
  tmpOpen = 1
  address tso "ALLOC FI(VSAMIN) DA('Z86066.LOAN.VSAM') SHR REUSE"
  errRc = rc
  if errRc <> 0 then do
    errStep = 'ALLOC VSAM'
    lookResult = 'ERROR'
    signal cleanup
  end
  vsamOpen = 1
  queue " REPRO INFILE(VSAMIN) OUTFILE(TMPOUT) " ||,
    "FROMKEY('" || appId || "') TOKEY('" || appId || "')"
  address tso "EXECIO 1 DISKW SYSIN (FINIS"
  errRc = rc
  if errRc <> 0 then do
    errStep = 'WRITE SYSIN'
    lookResult = 'ERROR'
    signal cleanup
  end
  address tso "CALL *(IDCAMS)"
  idcamsRc = rc
  if idcamsRc <> 0 & idcamsRc <> 4 then do
    errRc = idcamsRc
    errStep = 'IDCAMS REPRO'
    lookResult = 'ERROR'
    signal cleanup
  end
  vsRec. = ''
  address tso "EXECIO 1 DISKR TMPOUT (STEM VSREC. FINIS"
  errRc = rc
  if errRc > 1 then do
    errStep = 'READ TMPOUT'
    lookResult = 'ERROR'
    signal cleanup
  end
  recs = vsRec.0
  if recs > 0 then do
    recordText = vsRec.1
    lookResult = 'FOUND'
    call parse_record
  end
end
else do
  errStep = 'BAD METHOD'
  errRc = 12
  lookResult = 'ERROR'
  signal cleanup
end

if lookResult = 'NOTFOUND' then do
  address tso "ALLOC FI(APPLIN) DA('Z86066.LOAN.APPL') SHR REUSE"
  errRc = rc
  if errRc <> 0 then do
    errStep = 'ALLOC APPL'
    lookResult = 'ERROR'
    signal cleanup
  end
  applOpen = 1
  address tso "EXECIO * DISKR APPLIN (STEM APPL. FINIS"
  errRc = rc
  if errRc <> 0 then do
    errStep = 'READ APPL'
    lookResult = 'ERROR'
    signal cleanup
  end
  recs = recs + appl.0
  do ix = 1 to appl.0
    if substr(appl.ix, 1, 8) = appId then do
      lookResult = 'PENDING'
      leave
    end
  end
end
signal cleanup

/* Copy the decision columns into local return fields. */
parse_record:
name = strip(substr(recordText, 9, 20))
ltype = strip(substr(recordText, 29, 2))
amt = strip(substr(recordText, 31, 8))
vinc = strip(substr(recordText, 39, 8))
score = strip(substr(recordText, 47, 3))
status = strip(substr(recordText, 50, 10))
reason = strip(substr(recordText, 60, 20))
return

/* Release all files and delete temporary IDCAMS data sets. */
cleanup:
if decOpen = 1 then do
  address tso "FREE FI(DECIN)"
  call note_free 'FREE DECIDED'
end
if applOpen = 1 then do
  address tso "FREE FI(APPLIN)"
  call note_free 'FREE APPL'
end
if vsamOpen = 1 then do
  address tso "FREE FI(VSAMIN)"
  call note_free 'FREE VSAM'
end
if ctlOpen = 1 then do
  address tso "FREE FI(SYSIN) DELETE"
  call note_free 'DELETE SYSIN'
end
if outOpen = 1 then do
  address tso "FREE FI(SYSPRINT) DELETE"
  call note_free 'DELETE SYSPRINT'
end
if tmpOpen = 1 then do
  address tso "FREE FI(TMPOUT) DELETE"
  call note_free 'DELETE TMPOUT'
end
if lookResult = 'ERROR' then do
  reason = errStep || ' RC' || errRc
  reason = left(reason, 20)
end
return left(lookResult, 8) || left(name, 20) || left(ltype, 2) ||,
  left(amt, 8) || left(vinc, 8) || left(score, 3) ||,
  left(status, 10) || left(reason, 20)

/* Save a cleanup error if there was no earlier error. */
note_free:
if rc <> 0 & lookResult <> 'ERROR' then do
  lookResult = 'ERROR'
  errStep = arg(1)
  errRc = rc
end
return
