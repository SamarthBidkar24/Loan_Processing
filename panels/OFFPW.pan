)ATTR
% TYPE(TEXT) INTENS(HIGH)
+ TYPE(TEXT) INTENS(LOW)
_ TYPE(INPUT) INTENS(NON) CAPS(ON) JUST(LEFT)
? TYPE(INPUT) INTENS(NON) CAPS(OFF) JUST(LEFT)
! TYPE(OUTPUT) INTENS(HIGH)
)BODY WIDTH(80)
% ADD BANK OFFICIAL
+
+ Official ID . . . . :_OID    +  Up to 8 characters
+ Password . . . . . .:?PW                  +
+ Confirm password . :?CFPW                +
+ Password fields stay blank while typing.
+
!ERRMSG
+
+ Enter = save, F3 = cancel
)INIT
  .CURSOR = OID
)END
