)ATTR
% TYPE(TEXT) INTENS(HIGH)
+ TYPE(TEXT) INTENS(LOW)
_ TYPE(INPUT) INTENS(HIGH) CAPS(ON) JUST(LEFT)
! TYPE(OUTPUT) INTENS(HIGH)
)BODY WIDTH(80)
% BANK OFFICIAL MENU
+
+ 1 Search application status
+ 2 Generate full status report
+ 3 View latest report on screen
+ 4 How to download the report
+ X Log out
+
+ Report time: &RTIME
+ Applications in report: &RPTN  Decided: &DECN
+ &FMSG
+
+ Option: _OPT+  !ERRMSG+
)INIT
  .CURSOR = OPT
)END
