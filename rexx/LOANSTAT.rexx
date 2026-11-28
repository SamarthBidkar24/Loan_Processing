/* REXX */
/* Display one decision by using IDCAMS PRINT on the VSAM KSDS. */
parse upper arg appId
appId = strip(appId)

/* Ask for an ID when the caller did not pass one. */
if appId = '' then do
  say 'Application ID:'
  pull appId
  appId = translate(strip(appId))
end

/* Check that the supplied key has the expected eight characters. */
if length(appId) <> 8 then do
  say 'ERROR: Application ID must be exactly 8 characters.'
  exit 12
end

/* Build one IDCAMS PRINT request for exactly this key. */
printCommand = "  PRINT INFILE(VSAMIN) CHARACTER FROMKEY('" ||,
               appId || "') TOKEY('" || appId || "')"
queue printCommand

/* Write the IDCAMS command to the temporary SYSIN data set. */
address tso "EXECIO 1 DISKW SYSIN (FINIS"
if rc <> 0 then do
  say 'ERROR: Could not write IDCAMS SYSIN. RC=' rc
  exit 12
end

/* Run IDCAMS using the DD statements allocated by the JCL step. */
address tso "CALL *(IDCAMS)"
idcamsRc = rc

/* Read SYSPRINT even when IDCAMS returns an error. */
address tso "EXECIO * DISKR SYSPRINT (STEM PRINTLINE. FINIS"
readRc = rc
if readRc <> 0 then do
  say 'ERROR: Could not read IDCAMS SYSPRINT. RC=' readRc
  say 'IDCAMS return code was' idcamsRc
  exit 12
end

/* IDCAMS reports a positioning error when the exact key is absent. */
if idcamsRc > 4 then do
  notFound = 0
  do lineNumber = 1 to printLine.0
    if pos('IDC3006I', printLine.lineNumber) > 0 then notFound = 1
  end
  if notFound = 1 then do
    say 'APPLICATION NOT FOUND'
    exit 0
  end

  /* Show other IDCAMS messages before returning an error. */
  say 'ERROR: IDCAMS failed. RC=' idcamsRc
  do lineNumber = 1 to printLine.0
    say strip(substr(printLine.lineNumber, 2))
  end
  exit 12
end

/* Find the printed record matching the requested ID. */
found = 0
do lineNumber = 1 to printLine.0
  /* SYSPRINT is FBA, so skip its carriage-control byte. */
  recordText = substr(printLine.lineNumber, 2, 80)
  if length(recordText) = 80 then do
    if substr(recordText, 1, 8) = appId then do
      found = 1
      leave
    end
  end
end

/* Show the requested fields or report that the key was not found. */
if found = 0 then do
  say 'APPLICATION NOT FOUND'
  exit 0
end

say 'APP-ID: ' strip(substr(recordText, 1, 8))
say 'NAME: ' strip(substr(recordText, 9, 20))
say 'LOAN AMOUNT: ' strip(substr(recordText, 31, 8))
say 'CREDIT SCORE: ' strip(substr(recordText, 47, 3))
say 'STATUS: ' strip(substr(recordText, 50, 10))
say 'REASON: ' strip(substr(recordText, 60, 20))
exit 0
