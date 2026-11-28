/* REXX */
/* Show the main menu and route the selected option. */
address ispexec
address ispexec "VERASE (LNMENU) PROFILE"
lnmenu = 'Y'
address ispexec "VPUT (LNMENU) PROFILE"
if rc <> 0 then do
  say 'Could not set LOANMENU marker. RC=' rc
  exit 12
end
profileOwned = 1
panelOwned = 0
execOwned = 0
"LIBDEF ISPPLIB DATASET ID('Z86066.LOAN.PANELS')"
if rc <> 0 then do
  say 'Could not attach the loan panel library. RC=' rc
  exitCode = 12
  signal CLEANUP
end
panelOwned = 1

/* Add the project exec library to this TSO session search order. */
address tso "ALTLIB ACTIVATE APPLICATION(EXEC) " ||,
  "DATASET('Z86066.LOAN.REXX')"
activateRc = rc
if activateRc <> 0 then do
  say 'Could not activate Z86066.LOAN.REXX. RC=' activateRc
  exitCode = 12
  signal CLEANUP
end
execOwned = 1

exitCode = 0
zerrmsg = ' '
do forever
  zcmd = ''
  "DISPLAY PANEL(MENU)"
  displayRc = rc
  if displayRc <> 0 then do
    if displayRc <> 8 then do
      say 'Menu display failed. RC=' displayRc
      exitCode = 12
    end
    leave
  end

  choice = translate(strip(zcmd))
  select
    when choice = '1' then do
      address ispexec "SELECT CMD(%LOANAPP)"
      zerrmsg = ' '
    end
    when choice = '2' then do
      address ispexec "SELECT CMD(%OFFMENU)"
      zerrmsg = ' '
    end
    when choice = 'X' then leave
    otherwise zerrmsg = 'Invalid choice. Enter 1, 2, or X.'
  end
end

/* Always remove both temporary libraries before returning. */
CLEANUP:
if execOwned = 1 then do
  address tso "ALTLIB DEACTIVATE APPLICATION(EXEC)"
  deactivateRc = rc
  if deactivateRc <> 0 then do
    say 'ALTLIB deactivation failed. RC=' deactivateRc
    exitCode = 12
  end
end
if panelOwned = 1 then do
  address ispexec "LIBDEF ISPPLIB"
  if rc <> 0 then do
    say 'Could not remove the panel library. RC=' rc
    exitCode = 12
  end
end
if profileOwned = 1 then address ispexec "VERASE (LNMENU) PROFILE"
exit exitCode
