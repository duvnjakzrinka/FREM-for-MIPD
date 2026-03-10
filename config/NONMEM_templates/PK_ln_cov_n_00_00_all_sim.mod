;; 1. Based on: 
;; 2. Description: Simulation {{scaffold_data_no}}

$PROBLEM Simulation study - FREM for MIPD

$INPUT 
  ID TIME EVID AMT DV FREMTYPE COV2

$DATA ../data/scaffold_data_{{scaffold_data_no}}.csv IGNORE=@

$SUBROUTINES 
  ADVAN1 TRANS2 ; 1 - compartment iv model

$PK
  CL = THETA(1) * EXP(ETA(1) + ({{CL_ln_cond_shift}})) ; shift is a conditional mean of eta (NONMEM assumes mean of 0 when simulating)
  V = THETA(2) * EXP(ETA(2) +  ({{VC_ln_cond_shift}}))
  COV1 = THETA(3) + ETA(3)


; calculate deviations in PK parameters from the typical values conditioned also on COV1
  CONDETA1 = ETA(1) - (ETA(3) * (({{omega_CL_COV1_sim}}) / ({{omega_COV1_sim}})))
  CONDETA2 = ETA(2) - (ETA(3) * (({{omega_VC_COV1_sim}}) / ({{omega_COV1_sim}})))

  S1 = V

$THETA
  ({{CL_median}}) ; CL
  ({{VC_median}}) ; V
  ({{COV1_n_cond}}) ; COV1 conditional mean

$OMEGA BLOCK(3)
{{omega_block_sim}}

$SIGMA
  {{RUV_PK_var}} ; RUV_PROP
  {{RUV_COV2_sigma}} ; EPSCOV

$ERROR
  IF (FREMTYPE.EQ.0) THEN
  IPRED = F
  Y = IPRED * (1 + EPS(1))
  PKRES = DV - IPRED
  END IF


  ; COV1
  IF (FREMTYPE.EQ.1) THEN
    Y = COV1 + EPS(2)
    IPRED = COV1
  END IF

$SIMULATION (123) ONLYSIMULATION NSUBPROBLEMS=1

$TABLE ID TIME EVID AMT DV FREMTYPE IPRED CL V COV1 COV2 CONDETA1 CONDETA2 PKRES MDV NOAPPEND NOPRINT ONEHEADER FILE={{scaffold_data_no}}_sim.tab
