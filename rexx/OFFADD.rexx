/* REXX */
/* Add an official with a demo salted password check. */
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
    say 'Could not attach OFFPW panel library. RC=' rc
    return 12
  end
  panelOwned = 1
  address tso "ALTLIB ACTIVATE APPLICATION(EXEC) " ||,
    "DATASET('Z86066.LOAN.REXX')"
  if rc <> 0 then do
    say 'Could not activate loan exec library. RC=' rc
    call remove_panel_lib
    return 12
  end
  execOwned = 1
end
oid = ''
pw = ''
cfpw = ''
errmsg = ''
do forever
  "DISPLAY PANEL(OFFPW)"
  if rc = 8 then do
    oid = ''
    pw = ''
    cfpw = ''
    errmsg = ''
    call remove_panel_lib
    return
  end
  if rc <> 0 then do
    say 'OFFPW panel display failed. RC=' rc
    call remove_panel_lib
    return 12
  end
  oid = NORMCRED(oid, 'ID')
  pw = NORMCRED(pw, 'PW')
  cfpw = NORMCRED(cfpw, 'PW')
  if oid = '' | length(oid) > 8 then
    errmsg = 'OFFICIAL ID IS REQUIRED, MAXIMUM 8 CHARACTERS'
  else if pw = '' then errmsg = 'PASSWORD IS REQUIRED'
  else if pw <> cfpw then errmsg = 'PASSWORDS DO NOT MATCH'
  else do
    call check_existing
    if found = 1 then errmsg = 'OFFICIAL ID ALREADY EXISTS'
    else if errRc <> 0 then errmsg = 'OFFICIAL FILE ERROR'
    else do
      seedText = time('L')
      seedDigits = ''
      do seedPos = 1 to length(seedText)
        seedChar = substr(seedText, seedPos, 1)
        if verify(seedChar, '0123456789') = 0 then
          seedDigits = seedDigits || seedChar
      end
      saltSeed = right(seedDigits, 9, '0')
      salt = right(random(0, 999, saltSeed), 3, '0') ||,
        right(random(0, 999), 3, '0')
      salt = strip(translate(salt, ' ', '00'x), 'B')
      check = PWCHECK(pw, salt)
      if check = 'BADSALT' | check = 'BADPW' then do
        if check = 'BADSALT' then
          errmsg = 'PASSWORD CHECK FAILED: INVALID SALT'
        else errmsg = 'PASSWORD CHECK FAILED: EMPTY PASSWORD'
        pw = ''
        cfpw = ''
        "DISPLAY PANEL(OFFPW)"
        call remove_panel_lib
        return 12
      end
      rec = left(oid, 8) || check || right(salt, 6, '0') ||,
        copies(' ', 56)
      address tso "ALLOC FI(OFFOUT) DA('Z86066.LOAN.OFFICIAL')",
        "MOD REUSE"
      if rc <> 0 then errmsg = 'OFFICIAL FILE OPEN FAILED'
      else do
        queue rec
        address tso "EXECIO 1 DISKW OFFOUT (FINIS"
        wrRc = rc
        address tso "FREE FI(OFFOUT)"
        freeRc = rc
        if wrRc <> 0 | freeRc <> 0 then
          errmsg = 'OFFICIAL FILE WRITE FAILED'
        else do
          pw = ''
          cfpw = ''
          say 'Official account saved.'
          call remove_panel_lib
          return
        end
      end
    end
  end
end

/* Scan official IDs in short blocks and check every EXECIO status. */
check_existing:
found = 0
errRc = 0
address tso "ALLOC FI(OFFIN) DA('Z86066.LOAN.OFFICIAL') SHR REUSE"
if rc <> 0 then do
  errRc = rc
  return
end
do forever
  address tso "EXECIO 100 DISKR OFFIN (STEM offRec."
  if rc > 2 then do
    errRc = rc
    leave
  end
  do ix = 1 to offRec.0
    if substr(offRec.ix, 1, 8) = left(oid, 8) then do
      found = 1
      leave
    end
  end
  if found = 1 | offRec.0 = 0 then leave
end
address tso "EXECIO 0 DISKR OFFIN (FINIS"
if rc <> 0 then do
  errRc = rc
  address tso "FREE FI(OFFIN)"
  return
end
address tso "FREE FI(OFFIN)"
if rc <> 0 then errRc = rc
return

/* Remove the panel library definition before leaving this exec. */
remove_panel_lib:
if execOwned = 1 then do
  address tso "ALTLIB DEACTIVATE APPLICATION(EXEC)"
  if rc <> 0 then say 'ALTLIB cleanup failed. RC=' rc
end
if panelOwned = 1 then do
  address ispexec "LIBDEF ISPPLIB"
  if rc <> 0 then say 'Panel library cleanup failed. RC=' rc
end
return
