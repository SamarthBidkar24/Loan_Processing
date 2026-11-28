)ATTR
% TYPE(TEXT) INTENS(HIGH)
+ TYPE(TEXT) INTENS(LOW)
_ TYPE(INPUT) INTENS(HIGH) CAPS(ON) JUST(LEFT)
! TYPE(OUTPUT) INTENS(HIGH)
)BODY WIDTH(80)
% LOAN APPLICATION
+
+ Name . . . . . . . :_NM                  +  Letters only
+ PAN . . . . . . . .:_PN        +  Format ABCDE1234F
+ Mobile . . . . . . :_MO        +  10 digits, starts 6-9
+ Loan type . . . . .:_TY+  HL PL CL VL
+ Loan amount . . . .:_AMT     +  Rupees, digits only
+ Annual income . . .:_INC     +  Rupees per year, digits only
+
!ERRMSG
+
+ Enter = submit, F3 = back
)INIT
  .CURSOR = &CURFLD
)END
