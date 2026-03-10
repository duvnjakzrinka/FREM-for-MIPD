;; 1. Based on: 
;; 2. Description: FREM {{scaffold_data_no}}_{{no_conc_av}}

$PROBLEM Simulation study - FREM for MIPD

$INPUT 
  ID TIME EVID AMT DV FREMTYPE TRUEIPRED TRUECL TRUEV TRUECOV1 TRUECOV2 CONDETA1 CONDETA2 PKRES MDV COV1=DROP

$DATA ../data/data_{{scaffold_data_no}}_{{no_conc_av}}.csv IGNORE=@

$SUBROUTINES 
  ADVAN1 TRANS2 ; 1 - compartment iv model

$PK
  POPCL = THETA(1)
  CL = POPCL * EXP(ETA(1))

  POPV = THETA(2)
  V = POPV * EXP(ETA(2))

  COV1 = THETA(3) + ETA(3)
  COV2 = THETA(4) + ETA(4)

  S1 = V

$THETA
  ({{CL_median}}) ; CL
  ({{VC_median}}) ; V
  ({{COV1_center}}) ; COV1
  ({{COV2_center}}) ; COV2

$OMEGA BLOCK(4)
  {{omega_block_frem}}

$SIGMA
  {{RUV_PK_var}} ; RUV_PROP
  {{RUV_COV2_sigma}} ; EPSCOV

$ERROR
  IF (FREMTYPE.EQ.0) THEN
  IPRED = F
  Y = IPRED * (1 + EPS(1))
  END IF


  ; COV1
  IF (FREMTYPE.EQ.1) THEN
    Y = COV1 + EPS(2)
    IPRED = COV1
  END IF

  ; COV2
  IF (FREMTYPE.EQ.2) THEN
    Y = COV2 + EPS(2)
    IPRED = COV2
  END IF

$ESTIMATION METHOD=1 INTER MAXEVAL=0

$TABLE ID TIME EVID AMT DV FREMTYPE TRUEIPRED TRUECL TRUEV TRUECOV1 TRUECOV2 CONDETA1 CONDETA2 PKRES ETA1 ETA2 ETA3 ETA4 MDV CL V IPRED POPCL POPV NOAPPEND NOPRINT ONEHEADER FILE={{scaffold_data_no}}_{{no_conc_av}}_FREM.tab
