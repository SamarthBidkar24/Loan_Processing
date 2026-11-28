/* REXX */
/* Show both lookup methods without displaying an ISPF panel. */
parse upper arg appId
if appId = '' then do
  say 'Usage: LOOKTEST LN000101'
  exit 12
end
lookupText = STATLOOK(appId, 'DECIDED')
call show_result 'DECIDED', lookupText
lookupText = STATLOOK(appId, 'VSAM')
call show_result 'VSAM', lookupText
exit 0

/* Print one lookup result on one line. */
show_result:
method = arg(1)
lineRec = arg(2)
resValue = strip(substr(lineRec, 1, 8))
status = strip(substr(lineRec, 50, 10))
reason = strip(substr(lineRec, 60, 20))
say method 'RESULT=' resValue 'STATUS=' status 'REASON=' reason
call debug_write method || ' RESULT=' || resValue ||,
  ' STATUS=' || status || ' REASON=' || reason
return

/* Append one lookup result to the diagnostic data set. */
debug_write:
nowText = time('N')
nowTime = substr(nowText, 1, 2) || substr(nowText, 4, 2)
nowText = nowTime || substr(nowText, 7, 2)
debugRec = left(nowText || ' LOOKTEST ' || arg(1), 80)
address tso "ALLOC FI(DBGOUT) DA('Z86066.LOAN.DEBUG') MOD REUSE"
if rc = 0 then do
  queue debugRec
  address tso "EXECIO 1 DISKW DBGOUT (FINIS"
  address tso "FREE FI(DBGOUT)"
end
return
