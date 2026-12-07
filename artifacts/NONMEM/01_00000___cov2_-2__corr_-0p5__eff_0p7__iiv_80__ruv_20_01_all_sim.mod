;; 1. Based on: 
;; 2. Description: Simulation 01_00000___cov2_-2__corr_-0p5__eff_0p7__iiv_80__ruv_20_01

$PROBLEM Simulation study - FREM for MIPD

$INPUT 
  ID TIME EVID AMT DV FREMTYPE COV2

$DATA ../data/scaffold_data_01_00000___cov2_-2__corr_-0p5__eff_0p7__iiv_80__ruv_20_01.csv IGNORE=@

$SUBROUTINES 
  ADVAN1 TRANS2 ; 1 - compartment iv model

$PK
  CL = THETA(1) * EXP(ETA(1) + (-0.984685043046135)) ; shift is a conditional mean of eta (NONMEM assumes mean of 0 when simulating)
  V = THETA(2) * EXP(ETA(2) +  (-0.158433760348292))
  COV1 = THETA(3) + ETA(3)


; calculate deviations in PK parameters from the typical values conditioned also on COV1
  CONDETA1 = ETA(1) - (ETA(3) * ((0.351673229659334) / (75)))
  CONDETA2 = ETA(2) - (ETA(3) * ((-0.39608440087073) / (75)))

  S1 = V

$THETA
  (4) ; CL
  (40) ; V
  (60) ; COV1 conditional mean

$OMEGA BLOCK(3)
0.252295083336415 0.016715073656627 0.0329453990487563 0.351673229659334 -0.39608440087073 75

$SIGMA
  0.04 ; RUV_PROP
  0.0000001 FIX ; EPSCOV

$ERROR
  IF (FREMTYPE.EQ.0) THEN
  IPRED = F
  Y = IPRED * (1 + EPS(1))
  PKRES = Y - IPRED
  END IF


  ; COV1
  IF (FREMTYPE.EQ.1) THEN
    Y = COV1 + EPS(2)
    IPRED = COV1
  END IF

$SIMULATION (123) ONLYSIMULATION NSUBPROBLEMS=1

$TABLE ID TIME EVID AMT DV FREMTYPE IPRED CL V COV1 COV2 CONDETA1 CONDETA2 PKRES MDV NOAPPEND NOPRINT ONEHEADER FILE=01_00000___cov2_-2__corr_-0p5__eff_0p7__iiv_80__ruv_20_01_sim.tab
