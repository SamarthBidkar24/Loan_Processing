/* REXX */
/* Display fixed sample values on the status panel. */
address ispexec "CONTROL ERRORS CANCEL"
if rc <> 0 then exit 12
address ispexec "LIBDEF ISPPLIB DATASET ID('Z86066.LOAN.PANELS')"
if rc <> 0 then exit 12
appno = 'LN000000'
sname = 'TEST USER'
stype = 'HL'
samt = '500000'
svinc = '800000'
sscore = '742'
sstat = 'APPROVED'
sreason = 'MEETS CRITERIA'
smsg = ''
address ispexec "DISPLAY PANEL(STATUS)"
dispRc = rc
call debug_write 'STATUS-DISPLAY RC=' || dispRc
address ispexec "LIBDEF ISPPLIB"
freeRc = rc
if freeRc <> 0 then say 'LIBDEF CLEANUP RC=' freeRc
exit dispRc

/* Append a diagnostic line to the debug data set. */
debug_write:
nowText = time('N')
nowTime = substr(nowText, 1, 2) || substr(nowText, 4, 2)
nowText = nowTime || substr(nowText, 7, 2)
debugRec = left(nowText || ' STATTEST ' || arg(1), 80)
address tso "ALLOC FI(DBGOUT) DA('Z86066.LOAN.DEBUG') MOD REUSE"
if rc = 0 then do
  queue debugRec
  address tso "EXECIO 1 DISKW DBGOUT (FINIS"
  address tso "FREE FI(DBGOUT)"
end
return
