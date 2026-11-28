# Existing Mainframe Setup

This note records names found in the checked-in JCL and in the JES and Zowe
information supplied for this project. Values are separated by evidence type.

## Confirmed from supplied system evidence

| Purpose | Existing value | Evidence |
|---|---|---|
| User ID and HLQ | Z86066 | Supplied JES job logs |
| Source and copybook library | Z86066.SOURCE | Compile spool and Zowe view |
| Source library format | PO-E, FB, LRECL 80 | Supplied Zowe properties |
| Load library | Z86066.LOAD | Zowe view and successful compile run |
| VSAM decisions cluster | Z86066.LOAN.VSAM | Supplied IDCAMS output |
| JCL library | Z86066.JCL | Supplied Zowe screenshots |
| Compile procedure | IGYWCL | Successful compile job expansion |
| Compile procedure COBOL step | COBOL | Successful compile job expansion |
| Compile procedure link step | LKED | Successful compile job expansion |
| Compile procedure STEPLIB | IGY650.SIGYCOMP, CEE.SCEERUN, CEE.SCEERUN2 | Expanded job output |
| Program runtime STEPLIB | Z86066.LOAD | COMPRUN JCL and Zowe view |
| Job card used for successful compile | //COMPRUN JOB (Z86066),'LOANVAL' | Supplied successful job output |

The compile procedure system libraries above are from the supplied JES
expansion. They are site-managed values and should not be copied into new
program JCL as local STEPLIB overrides.

## Dataset names used by the loan jobs

The local JCL uses these names after substituting the confirmed HLQ Z86066:

- Z86066.LOAN.APPL
- Z86066.LOAN.KYC
- Z86066.LOAN.BUREAU
- Z86066.LOAN.INCOME
- Z86066.LOAN.APPL.SORTED
- Z86066.LOAN.KYC.SORTED
- Z86066.LOAN.BUREAU.SORTED
- Z86066.LOAN.INCOME.SORTED
- Z86066.LOAN.DECIDED
- Z86066.LOAN.VSAM

The compile JCL directs source and COPY lookup to Z86066.SOURCE. It directs
the link-edit output and the runtime STEPLIB to Z86066.LOAD. No separate
COPYLIB or LOAN.LOADLIB is used by the confirmed setup.

## Values present in local JCL templates

The current COMPRUN.jcl contains JOB accounting value ACCT and SET HLQ=YOURID.
Its procedure name is IGYWCL. Its overrides name the procedure steps COBOL
and LKED. The corresponding confirmed values for this project are the
successful job card shown above, user ID Z86066, and the existing libraries
Z86066.SOURCE and Z86066.LOAD.

Other JCL members still contain ACCT or YOURID. Those are template values,
not evidence of a submitted job card or a configured system value. Where a
member uses SYSUID for IDCAMS names, the supplied logs show that SYSUID
resolves to Z86066.

## Notes on what is not confirmed

- No separate copybook library named Z86066.LOAN.COPYLIB was found in the
  local compile JCL or the supplied successful compile output.
- No separate load library named Z86066.LOAN.LOADLIB was found in the
  confirmed compile or runtime setup.
- The local JCL templates do not provide one common job card for every job.
  Use the existing job card style approved for each job at the site.
