diagnose_matrix <- function(A, tol = 1e-8) {
  # 1. Symmetry check
  if (!isSymmetric(A, tol = tol)) {
    message("Notice: Matrix is not strictly symmetric. Symmetrizing via (A + A')/2.")
  }
  A_sym <- (A + t(A)) / 2
  
  # 2. Diagonal / Variance checks
  diag_vals <- diag(A_sym)
  bad_diag <- which(diag_vals <= tol)
  if (length(bad_diag) > 0) {
    cat(sprintf("[!] Diagonal error: Parameter(s) %s have variance <= 0.\n", 
                paste(bad_diag, collapse = ", ")))
  }
  
  # 3. Eigenvalue Spectrum & Classification
  ev <- eigen(A_sym, symmetric = TRUE, only.values = TRUE)$values
  n_pos <- sum(ev > tol)
  n_neg <- sum(ev < -tol)
  n_zero <- sum(abs(ev) <= tol)
  
  classification <- if (n_pos == length(ev)) {
    "Positive Definite"
  } else if (n_neg == length(ev)) {
    "Negative Definite"
  } else if (n_pos > 0 && n_neg > 0) {
    "Indefinite (has both positive and negative eigenvalues)"
  } else if (n_pos > 0 && n_neg == 0 && n_zero > 0) {
    "Positive Semidefinite (singular / boundary)"
  } else if (n_neg > 0 && n_pos == 0 && n_zero > 0) {
    "Negative Semidefinite"
  } else {
    "Zero Matrix"
  }
  
  cat("================ MATRIX DIAGNOSTIC ================\n")
  cat("Definiteness  :", classification, "\n")
  cat("Eigenvalues   :", paste(sprintf("%.4f", ev), collapse = ", "), "\n")
  cat("Determinant   :", sprintf("%.6f", det(A_sym)), "\n")
  
  # 4. Correlation Pairwise Check (Bounds [-1, 1])
  if (all(diag_vals > 0)) {
    cor_mat <- suppressWarnings(cov2cor(A_sym))
    bad_pairs <- which(abs(cor_mat) > 1 + 1e-6 & lower.tri(cor_mat), arr.ind = TRUE)
    
    if (nrow(bad_pairs) > 0) {
      cat("\nViolating Correlation Pairs (|r| > 1):\n")
      for (i in seq_len(nrow(bad_pairs))) {
        r <- bad_pairs[i, "row"]
        c <- bad_pairs[i, "col"]
        cat(sprintf("  -> ETA%d and ETA%d: r = %.4f (Covariance exceeds sqrt(Var%d * Var%d))\n",
                    r, c, cor_mat[r, c], r, c))
      }
    }
  }
  cat("===================================================\n")
}


matrix <- readRDS(here("artifacts", "varcov", "01000___cov2_-2__corr_0p5__eff_0p7__iiv_80__ruv_20_01_varcov_bundle.rds"))$cond$conditional_cov
diagnose_matrix(matrix)
