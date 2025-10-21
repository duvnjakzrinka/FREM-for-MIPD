;; 1. Based on: 
;; 2. Description: 

$PROBLEM Simulation study - FREM for MIPD

$INPUT 
  ID TIME EVID AMT DV FREMTYPE COV2

$DATA ../data/scaffold_data.csv IGNORE=@

$SUBROUTINES 
  ADVAN1 TRANS2 ; 1 - compartment iv model

$PK
  CL = THETA(1) * EXP(ETA(1) + 0.4923) ; shift is a conditional mean of eta (NONMEM assumes mean of 0 when simulating)
  V = THETA(2) * EXP(ETA(2) + 0.0792)
  COV1 = THETA(3) + ETA(3)
;  COV2 = THETA(4) + ETA(4)

  S1 = V

$THETA
  (0, 4) ; CL
  (0, 40) ; V
  (45) ; COV1 ; here I changed the value of mean from 50 to 45
;  (70) ; COV2

$OMEGA BLOCK(3)
  0.2523 ; IIV - CL
  0.0167 0.0329 ; IIV - V
  0.3517  -0.3961  75 ; IIV - COV1
;  14  2  -125  625 ; IIV - COV2

$SIGMA
  0.0392207 ; RUV_PROP (20% CV)
  0.0000001 FIX ; EPSCOV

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

$SIMULATION (123) ONLYSIMULATION NSUBPROBLEMS=1

$TABLE ID TIME EVID AMT DV FREMTYPE IPRED CL V COV1 COV2 ETAS(1:LAST) MDV NOAPPEND NOPRINT ONEHEADER FILE=01_sim.tab
