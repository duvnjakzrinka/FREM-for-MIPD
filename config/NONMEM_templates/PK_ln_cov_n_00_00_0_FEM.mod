;; 1. Based on: 
;; 2. Description: FEM {{scaffold_data_no}}_{{no_conc_av}}

$PROBLEM Simulation study - FREM for MIPD

$INPUT
  ID TIME EVID AMT DV FREMTYPE TRUEIPRED TRUECL TRUEV TRUECOV1 TRUECOV2 CONDETA1 CONDETA2 PKRES MDV COV1

$DATA ../data/data_{{scaffold_data_no}}_{{no_conc_av}}.csv IGNORE=@ IGNORE(FREMTYPE.GT.0)

$SUBROUTINES
  ADVAN1 TRANS2 ; 1 - compartment iv model

$PK
  POPCL = THETA(1)
  TVCL = POPCL * EXP({{COV1_CL_effect}} * (COV1 - {{COV1_center}})) ; * EXP({{COV2_CL_effect}} * (COV2 - {{COV2_center}})) ; COV2 effected is cancelled out when median is assumed
  CL = TVCL * EXP(ETA(1))

  POPV = THETA(2)
  TVV = POPV * EXP({{COV1_VC_effect}} * (COV1 - {{COV1_center}})) ; * EXP({{COV2_VC_effect}} * (COV2 - {{COV2_center}})) ; COV2 effected is cancelled out when median is assumed
  V = TVV * EXP(ETA(2))

  S1 = V

$THETA
  ({{CL_median}}) ; CL
  ({{VC_median}}) ; V

$OMEGA BLOCK(2)
  {{omega_block_fem}}

$SIGMA
  {{RUV_PK_var}} ; RUV_PROP

$ERROR
  IF (FREMTYPE .EQ. 0) THEN
    IPRED = F
    Y = IPRED * (1 + EPS(1))
    END IF

$ESTIMATION METHOD=1 INTER MAXEVAL=0

$TABLE ID TIME EVID AMT DV FREMTYPE TRUEIPRED TRUECL TRUEV TRUECOV1 TRUECOV2 CONDETA1 CONDETA2 PKRES ETA1 ETA2 MDV CL V IPRED POPCL POPV NOAPPEND NOPRINT ONEHEADER FILE={{scaffold_data_no}}_{{no_conc_av}}_FEM.tab
