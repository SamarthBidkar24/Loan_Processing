/* REXX */
/* Normalize one credential while preserving password case. */
parse arg raw, kind
x = translate(raw, ' ', '00'x)
x = strip(x, 'B')
if translate(kind) = 'ID' then x = translate(x)
return x
